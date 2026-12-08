public without sharing class ContributionScheduleService {

    public static Integer generateForCycle(Id cycleId) {
        if (cycleId == null) {
            throw new AuraHandledException('A Savings Cycle ID is required.');
        }

        Savings_Cycle__c cycle = [
            SELECT Id, Status__c, Start_Date__c, End_Date__c,
                   Savings_Group__r.Frequency__c,
                   Savings_Group__r.Contribution_Amount__c
            FROM Savings_Cycle__c
            WHERE Id = :cycleId
            LIMIT 1
        ];

        if (cycle.Status__c != 'Active') {
            throw new AuraHandledException(
                'Contributions can only be generated for an Active cycle.'
            );
        }

        if (cycle.Start_Date__c == null || cycle.End_Date__c == null
            || cycle.End_Date__c < cycle.Start_Date__c) {
            throw new AuraHandledException(
                'The cycle must have valid start and end dates.'
            );
        }

        String frequency = cycle.Savings_Group__r.Frequency__c;
        Decimal amount = cycle.Savings_Group__r.Contribution_Amount__c;

        if (frequency != 'Weekly' && frequency != 'Monthly') {
            throw new AuraHandledException(
                'The group contribution frequency must be Weekly or Monthly.'
            );
        }

        if (amount == null || amount <= 0) {
            throw new AuraHandledException(
                'The group contribution amount must be greater than zero.'
            );
        }

        List<Membership__c> activeMemberships = [
            SELECT Id
            FROM Membership__c
            WHERE Savings_Group__c = :cycle.Savings_Group__c
            AND Status__c = 'Active'
        ];

        if (activeMemberships.isEmpty()) {
            return 0;
        }

        List<Contribution__c> candidates = new List<Contribution__c>();
        Set<String> scheduleKeys = new Set<String>();

        for (Membership__c membership : activeMemberships) {
            Integer periodIndex = 0;

            while (true) {
                Date dueDate = frequency == 'Weekly'
                    ? cycle.Start_Date__c.addDays(periodIndex * 7)
                    : cycle.Start_Date__c.addMonths(periodIndex);

                if (dueDate > cycle.End_Date__c) {
                    break;
                }

                String scheduleKey =
                    String.valueOf(cycle.Id) + '|' +
                    String.valueOf(membership.Id) + '|' +
                    String.valueOf(dueDate);

                scheduleKeys.add(scheduleKey);

                candidates.add(new Contribution__c(
                    Savings_Cycle__c = cycle.Id,
                    Membership__c = membership.Id,
                    Due_Date__c = dueDate,
                    Amount_Due__c = amount,
                    Amount_Paid__c = 0,
                    Status__c = 'Pending',
                    Interest_Eligible__c = false,
                    Schedule_Key__c = scheduleKey
                ));

                periodIndex++;
            }
        }

        if (candidates.isEmpty()) {
            return 0;
        }

        // Never overwrite existing contributions, especially Paid records.
        Set<String> existingKeys = new Set<String>();

        for (Contribution__c existing : [
            SELECT Schedule_Key__c
            FROM Contribution__c
            WHERE Schedule_Key__c IN :scheduleKeys
        ]) {
            existingKeys.add(existing.Schedule_Key__c);
        }

        List<Contribution__c> missingContributions =
            new List<Contribution__c>();

        for (Contribution__c candidate : candidates) {
            if (!existingKeys.contains(candidate.Schedule_Key__c)) {
                missingContributions.add(candidate);
            }
        }

        if (missingContributions.isEmpty()) {
            return 0;
        }

        // The unique external ID protects against duplicate inserts,
        // including concurrent attempts to generate the same schedule.
        Savepoint sp = Database.setSavepoint();

        Database.SaveResult[] results =
            Database.insert(missingContributions, false);

        Integer insertedCount = 0;
        List<String> errors = new List<String>();

        for (Database.SaveResult result : results) {
            if (result.isSuccess()) {
                insertedCount++;
            } else {
                for (Database.Error error : result.getErrors()) {
                    if (error.getStatusCode() != StatusCode.DUPLICATE_VALUE) {
                        errors.add(error.getMessage());
                    }
                }
            }
        }

        if (!errors.isEmpty()) {
            Database.rollback(sp);
            throw new AuraHandledException(
                'Contribution schedule generation failed: ' +
                String.join(errors, '; ')
            );
        }

        return insertedCount;
    }
}
