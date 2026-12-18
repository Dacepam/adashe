public without sharing class ContributionScheduleService {
    public static Integer generateForCycle(Id cycleId) {
        if (cycleId == null) throw new AuraHandledException('A Savings Cycle ID is required.');
        Savings_Cycle__c cycle = [SELECT Id, Savings_Group__c, Status__c, Start_Date__c, End_Date__c,
            Contribution_Frequency_Snapshot__c, Contribution_Amount_Snapshot__c
            FROM Savings_Cycle__c WHERE Id = :cycleId LIMIT 1];
        if (cycle.Status__c != 'Active') throw new AuraHandledException('Contributions can only be generated for an Active cycle.');
        List<Membership__c> members = [SELECT Id, Activation_Date__c FROM Membership__c
            WHERE Savings_Group__c = :cycle.Savings_Group__c AND Status__c = 'Active'];
        List<Contribution__c> candidates = new List<Contribution__c>();
        appendCandidates(cycle, members, candidates);
        return insertMissing(candidates);
    }

    public static Integer generateForMemberships(Set<Id> membershipIds) {
        if (membershipIds == null || membershipIds.isEmpty()) return 0;
        List<Membership__c> memberships = [SELECT Id, Savings_Group__c, Activation_Date__c
            FROM Membership__c WHERE Id IN :membershipIds AND Status__c = 'Active'
            AND Activation_Date__c != null];
        Map<Id,List<Membership__c>> byGroup = new Map<Id,List<Membership__c>>();
        Set<Id> groupIds = new Set<Id>();
        for (Membership__c m : memberships) {
            groupIds.add(m.Savings_Group__c);
            if (!byGroup.containsKey(m.Savings_Group__c)) byGroup.put(m.Savings_Group__c,new List<Membership__c>());
            byGroup.get(m.Savings_Group__c).add(m);
        }
        if (groupIds.isEmpty()) return 0;
        List<Contribution__c> candidates = new List<Contribution__c>();
        for (Savings_Cycle__c c : [SELECT Id,Savings_Group__c,Status__c,Start_Date__c,End_Date__c,
            Contribution_Frequency_Snapshot__c,Contribution_Amount_Snapshot__c
            FROM Savings_Cycle__c WHERE Savings_Group__c IN :groupIds AND Status__c = 'Active']) {
            appendCandidates(c, byGroup.get(c.Savings_Group__c), candidates);
        }
        return insertMissing(candidates);
    }

    private static void appendCandidates(Savings_Cycle__c cycle,
        List<Membership__c> memberships, List<Contribution__c> candidates) {
        if (memberships == null || memberships.isEmpty()) return;
        String frequency = cycle.Contribution_Frequency_Snapshot__c;
        Decimal amount = cycle.Contribution_Amount_Snapshot__c;
        if (cycle.Start_Date__c == null || cycle.End_Date__c == null || cycle.End_Date__c < cycle.Start_Date__c)
            throw new AuraHandledException('The cycle must have valid start and end dates.');
        if (frequency != 'Weekly' && frequency != 'Monthly') throw new AuraHandledException('The cycle must have a locked Weekly or Monthly frequency.');
        if (amount == null || amount <= 0) throw new AuraHandledException('The cycle must have a positive locked contribution amount.');
        for (Membership__c m : memberships) {
            if (m.Activation_Date__c == null
                || m.Activation_Date__c > cycle.End_Date__c) {
                continue;
            }

            Integer index = 0;

            if (frequency == 'Weekly') {
                Integer daysFromStart =
                    cycle.Start_Date__c.daysBetween(m.Activation_Date__c);

                if (daysFromStart > 0) {
                    index = (daysFromStart + 6) / 7;
                }

            } else {
                Integer monthOffset =
                    ((m.Activation_Date__c.year()
                        - cycle.Start_Date__c.year()) * 12)
                    + m.Activation_Date__c.month()
                    - cycle.Start_Date__c.month();

                if (monthOffset > 0) {
                    index = monthOffset;
                }
            }

            // Correct the estimate against the actual cycle-anchored
            // date calculation. This preserves Salesforce addMonths()
            // month-end behavior (for example, Jan 31 -> Feb 28 -> Mar 31).
            while (dueDate(cycle, frequency, index)
                < m.Activation_Date__c) {
                index++;
            }

            while (index > 0
                && dueDate(cycle, frequency, index - 1)
                    >= m.Activation_Date__c) {
                index--;
            }

            Date due = dueDate(cycle, frequency, index);

            while (due <= cycle.End_Date__c) {
                String key = scheduleKey(cycle.Id, m.Id, due);
                candidates.add(new Contribution__c(Savings_Cycle__c=cycle.Id, Membership__c=m.Id,
                    Due_Date__c=due, Amount_Due__c=amount, Amount_Paid__c=0, Status__c='Pending',
                    Interest_Eligible__c=false, Schedule_Key__c=key));
                index++; due = dueDate(cycle,frequency,index);
            }
        }
    }

    private static Integer insertMissing(List<Contribution__c> candidates) {
        if (candidates.isEmpty()) return 0;
        Set<String> keys = new Set<String>();
        for (Contribution__c candidate : candidates) keys.add(candidate.Schedule_Key__c);
        Set<Id> cycleIds = new Set<Id>();
        Set<Id> membershipIds = new Set<Id>();
        Set<Date> dates = new Set<Date>();
        for (Contribution__c c : candidates) {
            cycleIds.add(c.Savings_Cycle__c);
            membershipIds.add(c.Membership__c);
            dates.add(c.Due_Date__c);
        }
        Set<String> existing = new Set<String>();
        for (Contribution__c c : [SELECT Schedule_Key__c, Savings_Cycle__c, Membership__c, Due_Date__c
            FROM Contribution__c WHERE Schedule_Key__c IN :keys OR
            (Savings_Cycle__c IN :cycleIds AND Membership__c IN :membershipIds AND Due_Date__c IN :dates)]) {
            String businessKey = scheduleKey(c.Savings_Cycle__c, c.Membership__c, c.Due_Date__c);
            if (!keys.contains(businessKey) && !keys.contains(c.Schedule_Key__c)) continue;
            if (c.Schedule_Key__c != null && c.Schedule_Key__c != businessKey) {
                throw new AuraHandledException('An existing contribution has a conflicting schedule key.');
            }
            existing.add(businessKey);
        }
        List<Contribution__c> missing = new List<Contribution__c>();
        for (Contribution__c c : candidates) if (!existing.contains(c.Schedule_Key__c)) missing.add(c);
        if (missing.isEmpty()) return 0;
        Savepoint sp = Database.setSavepoint();
        try {
            Database.SaveResult[] results = Database.insert(missing,false);
            Set<String> possibleCollisions = new Set<String>();
            for (Integer i = 0; i < results.size(); i++) {
                if (!results[i].isSuccess()) {
                    for (Database.Error error : results[i].getErrors()) {
                        if (error.getStatusCode() == StatusCode.DUPLICATE_VALUE
                            && (error.getFields().isEmpty() || error.getFields().contains('Schedule_Key__c'))) {
                            possibleCollisions.add(missing[i].Schedule_Key__c);
                        }
                    }
                }
            }
            Set<String> confirmedCollisions = new Set<String>();
            if (!possibleCollisions.isEmpty()) {
                for (Contribution__c record : [SELECT Schedule_Key__c, Savings_Cycle__c, Membership__c, Due_Date__c FROM Contribution__c
                    WHERE Schedule_Key__c IN :possibleCollisions]) {
                    if (record.Schedule_Key__c == scheduleKey(record.Savings_Cycle__c, record.Membership__c, record.Due_Date__c)) {
                        confirmedCollisions.add(record.Schedule_Key__c);
                    }
                }
            }
            Integer insertedCount = 0;
            List<String> errors = new List<String>();
            for (Integer i = 0; i < results.size(); i++) {
                if (results[i].isSuccess()) {
                    insertedCount++;
                    continue;
                }
                for (Database.Error error : results[i].getErrors()) {
                    Boolean intendedCollision = error.getStatusCode() == StatusCode.DUPLICATE_VALUE
                        && (error.getFields().isEmpty() || error.getFields().contains('Schedule_Key__c'))
                        && confirmedCollisions.contains(missing[i].Schedule_Key__c);
                    if (!intendedCollision) errors.add(error.getMessage());
                }
            }
            if (!errors.isEmpty()) {
                throw new AuraHandledException('Contribution schedule generation failed: ' + String.join(errors, '; '));
            }
            return insertedCount;
        } catch (Exception e) {
            Database.rollback(sp);
            throw e;
        } finally {
            Database.releaseSavepoint(sp);
        }
    }
    private static String scheduleKey(Id cycleId, Id membershipId, Date due) {
        return String.valueOf(cycleId) + '|' + String.valueOf(membershipId) + '|' + String.valueOf(due);
    }
    private static Date dueDate(Savings_Cycle__c c,String frequency,Integer index) {
        return frequency == 'Weekly' ? c.Start_Date__c.addDays(index*7) : c.Start_Date__c.addMonths(index);
    }
}
