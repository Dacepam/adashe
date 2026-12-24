public without sharing class CycleCloseoutService {
    public static List<Payout__c> closeCycle(Id cycleId) {
        if (cycleId == null) throw new AuraHandledException('A Savings Cycle ID is required.');

        Savings_Cycle__c cycle = [
            SELECT Id, Name, Status__c, Start_Date__c, End_Date__c,
                   Interest_Period_End__c, Interest_Rate__c, Interest_Type__c,
                   Savings_Group__c, Savings_Group__r.Group_Type__c
            FROM Savings_Cycle__c WHERE Id = :cycleId LIMIT 1 FOR UPDATE
        ];
        GroupOperationAuthorization.requireChairmanFinancialAuthority(cycle.Savings_Group__c);

        if (cycle.Status__c == 'Closed' || cycle.Status__c == 'Paid Out') {
            return [SELECT Id, Savings_Cycle__c, Membership__c, Principal__c,
                           Interest__c, Total__c, Status__c, Payout_Key__c
                    FROM Payout__c WHERE Savings_Cycle__c = :cycleId ORDER BY CreatedDate];
        }
        if (cycle.Status__c != 'Active') throw new AuraHandledException('Only Active cycles can be closed.');
        if (cycle.End_Date__c == null || cycle.End_Date__c > Date.today()) {
            throw new AuraHandledException('The cycle cannot close before its savings end date.');
        }
        if (cycle.Start_Date__c == null || cycle.Start_Date__c > cycle.End_Date__c) {
            throw new AuraHandledException('The cycle savings dates are invalid.');
        }

        List<Contribution__c> contributions = [
            SELECT Id, Membership__c, Due_Date__c, Amount_Due__c, Amount_Paid__c,
                   Paid_Date__c, Status__c, Interest_Eligible__c
            FROM Contribution__c WHERE Savings_Cycle__c = :cycleId
            ORDER BY Due_Date__c, CreatedDate
        ];
        if (contributions.isEmpty()) throw new AuraHandledException('A cycle with no contribution obligations cannot be closed.');

        Map<Id, List<InterestCalculator.Deposit>> depositsByMembership =
            new Map<Id, List<InterestCalculator.Deposit>>();
        Map<Id, Decimal> principalByMembership = new Map<Id, Decimal>();
        Map<Date, Decimal> rotatingPotsByDate = new Map<Date, Decimal>();

        for (Contribution__c contribution : contributions) {
            if (contribution.Status__c != 'Paid' && contribution.Status__c != 'Waived') {
                throw new AuraHandledException('All cycle contributions must be Paid or Waived before closing. Outstanding contribution: ' + contribution.Id);
            }
            if (contribution.Membership__c == null) throw new AuraHandledException('Every contribution must be linked to a membership.');
            if (!principalByMembership.containsKey(contribution.Membership__c)) {
                principalByMembership.put(contribution.Membership__c, 0);
                depositsByMembership.put(contribution.Membership__c, new List<InterestCalculator.Deposit>());
            }
            if (contribution.Status__c == 'Paid') {
                if (contribution.Amount_Paid__c == null || contribution.Amount_Paid__c <= 0 || contribution.Paid_Date__c == null) {
                    throw new AuraHandledException('Paid contributions must have a positive paid amount and payment date.');
                }
                principalByMembership.put(contribution.Membership__c,
                    principalByMembership.get(contribution.Membership__c) + contribution.Amount_Paid__c);
                depositsByMembership.get(contribution.Membership__c).add(
                    new InterestCalculator.Deposit(contribution.Paid_Date__c, contribution.Amount_Paid__c));
                if (contribution.Due_Date__c != null) {
                    Decimal currentPot = rotatingPotsByDate.containsKey(contribution.Due_Date__c)
                        ? rotatingPotsByDate.get(contribution.Due_Date__c) : 0;
                    rotatingPotsByDate.put(contribution.Due_Date__c, currentPot + contribution.Amount_Paid__c);
                }
            }
        }

        Map<Id, Membership__c> memberships = new Map<Id, Membership__c>([
            SELECT Id, Member__c, Member__r.Name
            FROM Membership__c WHERE Id IN :principalByMembership.keySet()
        ]);
        if (memberships.size() != principalByMembership.size()) {
            throw new AuraHandledException('One or more contribution memberships could not be found.');
        }

        List<Payout__c> payouts = new List<Payout__c>();
        String groupType = cycle.Savings_Group__r.Group_Type__c;
        if (groupType != 'Fixed Savings' && groupType != 'Savings With Interest' && groupType != 'Rotating') {
            throw new AuraHandledException('The savings group type is not supported for cycle closeout.');
        }
        if (groupType == 'Rotating') {
            List<Rotation_Slot__c> slots = [
                SELECT Id, Membership__c, Payout_Date__c, Position__c
                FROM Rotation_Slot__c WHERE Savings_Cycle__c = :cycleId
                ORDER BY Position__c
            ];
            if (slots.isEmpty()) throw new AuraHandledException('Rotating cycles require configured rotation slots.');
            Set<Id> slottedMemberships = new Set<Id>();
            for (Rotation_Slot__c slot : slots) {
                if (slot.Membership__c == null || slot.Payout_Date__c == null ||
                    slot.Payout_Date__c < cycle.Start_Date__c || slot.Payout_Date__c > cycle.End_Date__c ||
                    !memberships.containsKey(slot.Membership__c) ||
                    slottedMemberships.contains(slot.Membership__c)) {
                    throw new AuraHandledException('Rotation slots must have a unique active membership and payout date.');
                }
                slottedMemberships.add(slot.Membership__c);
                Decimal pot = rotatingPotsByDate.containsKey(slot.Payout_Date__c)
                    ? rotatingPotsByDate.get(slot.Payout_Date__c) : 0;
                if (pot <= 0) {
                    throw new AuraHandledException('No paid contribution pool matches rotation payout date ' + String.valueOf(slot.Payout_Date__c) + '. Align contribution due dates with rotation payout dates.');
                }
                payouts.add(buildPayout(cycleId, slot.Membership__c, pot, 0));
            }
            if (slottedMemberships.size() != memberships.size()) {
                throw new AuraHandledException('Every membership with cycle contributions must have exactly one rotation slot.');
            }
        } else {
            for (Id membershipId : principalByMembership.keySet()) {
                Decimal principal = principalByMembership.get(membershipId);
                Decimal interest = 0;
                if (groupType == 'Savings With Interest') {
                    if (cycle.Interest_Rate__c == null || cycle.Interest_Type__c == null ||
                        cycle.Interest_Period_End__c == null) {
                        throw new AuraHandledException('Interest terms are required to calculate cycle payouts.');
                    }
                    Integer months = cycle.Start_Date__c.monthsBetween(cycle.Interest_Period_End__c);
                    if (months < 1) months = 1;
                    InterestCalculator.Result result = InterestCalculator.calculate(
                        depositsByMembership.get(membershipId), cycle.Interest_Period_End__c,
                        cycle.Interest_Rate__c, cycle.Interest_Type__c, months);
                    interest = result.interest;
                }
                if (principal + interest <= 0) throw new AuraHandledException('A member payout must be greater than zero.');
                payouts.add(buildPayout(cycleId, membershipId, principal, interest));
            }
        }
        if (payouts.isEmpty()) throw new AuraHandledException('No payout obligations were calculated.');

        Savepoint sp = Database.setSavepoint();
        try {
            insert payouts;
            SavingsCycleTriggerHandler.closeInProgress = true;
            cycle.Status__c = 'Closed';
            update cycle;
        } catch (Exception e) {
            Database.rollback(sp);
            throw new AuraHandledException('Cycle close failed: ' + e.getMessage());
        } finally {
            SavingsCycleTriggerHandler.closeInProgress = false;
        }
        return payouts;
    }

    private static Payout__c buildPayout(Id cycleId, Id membershipId, Decimal principal, Decimal interest) {
        Decimal roundedPrincipal = principal.setScale(2);
        Decimal roundedInterest = interest.setScale(2);
        return new Payout__c(
            Savings_Cycle__c = cycleId,
            Membership__c = membershipId,
            Principal__c = roundedPrincipal,
            Interest__c = roundedInterest,
            Total__c = roundedPrincipal + roundedInterest,
            Status__c = 'Pending',
            Payout_Key__c = String.valueOf(cycleId) + ':' + String.valueOf(membershipId)
        );
    }
}
