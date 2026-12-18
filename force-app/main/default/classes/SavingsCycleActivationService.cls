public with sharing class SavingsCycleActivationService {

    public static void activateCycle(Id cycleId) {
        if (cycleId == null) {
            throw new AuraHandledException('A Savings Cycle ID is required.');
        }

        Savings_Cycle__c cycle = [
            SELECT Id, Status__c, Terms_Locked__c,
                   Start_Date__c, End_Date__c,
                   Interest_Rate__c, Interest_Type__c,
                   Interest_Period_End__c,
                   Savings_Group__c
            FROM Savings_Cycle__c
            WHERE Id = :cycleId
            LIMIT 1
            FOR UPDATE
        ];

        List<String> errors = new List<String>();

        if (cycle.Status__c != 'Draft') {
            errors.add('Only Draft cycles can be activated.');
        }

        if (cycle.Start_Date__c == null) {
            errors.add('Savings Start Date is required.');
        }

        if (cycle.End_Date__c == null) {
            errors.add('Savings End Date is required.');
        }

        if (cycle.Start_Date__c != null &&
            cycle.End_Date__c != null &&
            cycle.End_Date__c <= cycle.Start_Date__c) {
            errors.add('Savings End Date must be later than Savings Start Date.');
        }

        Savings_Group__c groupRecord = [SELECT Id, Group_Type__c FROM Savings_Group__c
            WHERE Id = :cycle.Savings_Group__c FOR UPDATE];
        String groupType = groupRecord.Group_Type__c;

        if (groupType == 'Savings With Interest') {
            if (cycle.Interest_Rate__c == null) {
                errors.add('Interest Rate is required.');
            }

            if (cycle.Interest_Type__c == null) {
                errors.add('Interest Type is required.');
            }

            if (cycle.Interest_Period_End__c == null) {
                errors.add('Interest Period End Date is required.');
            }

            if (cycle.Interest_Period_End__c != null &&
                cycle.End_Date__c != null &&
                cycle.Interest_Period_End__c > cycle.End_Date__c) {
                errors.add('Interest Period End Date cannot be later than Savings End Date.');
            }
        }

        if (groupType == 'Rotating') {
            validateRotationSlots(cycle, errors);
        }

        if (!errors.isEmpty()) {
            throw new AuraHandledException(
                'This cycle cannot be activated:\n- ' +
                String.join(errors, '\n- ')
            );
        }

        // Activation and schedule generation must succeed or fail together.
        Savepoint activationSavepoint = Database.setSavepoint();

        cycle.Status__c = 'Active';
        cycle.Terms_Locked__c = true;

        SavingsCycleTriggerHandler.activationInProgress = true;

        try {
            update cycle;
            ContributionScheduleService.generateForCycle(cycle.Id);
        } catch (Exception e) {
            Database.rollback(activationSavepoint);
            throw new AuraHandledException(
                'Cycle activation failed: ' + e.getMessage()
            );
        } finally {
            SavingsCycleTriggerHandler.activationInProgress = false;
            Database.releaseSavepoint(activationSavepoint);
        }
    }

    private static void validateRotationSlots(
        Savings_Cycle__c cycle,
        List<String> errors
    ) {
        List<Membership__c> activeMemberships = [
            SELECT Id
            FROM Membership__c
            WHERE Savings_Group__c = :cycle.Savings_Group__c
            AND Status__c = 'Active'
        ];

        if (activeMemberships.isEmpty()) {
            errors.add('A Rotating cycle must have at least one active membership.');
            return;
        }

        Set<Id> activeMembershipIds = new Set<Id>();

        for (Membership__c membership : activeMemberships) {
            activeMembershipIds.add(membership.Id);
        }

        List<Rotation_Slot__c> slots = [
            SELECT Id, Membership__c, Position__c
            FROM Rotation_Slot__c
            WHERE Savings_Cycle__c = :cycle.Id
        ];

        Set<Id> assignedMembershipIds = new Set<Id>();
        Set<Decimal> positions = new Set<Decimal>();

        for (Rotation_Slot__c slot : slots) {
            if (slot.Membership__c == null ||
                !activeMembershipIds.contains(slot.Membership__c)) {
                errors.add('A rotation slot is assigned to a membership that is not active in this group.');
                continue;
            }

            if (assignedMembershipIds.contains(slot.Membership__c)) {
                errors.add('Each active membership must have exactly one rotation slot.');
            } else {
                assignedMembershipIds.add(slot.Membership__c);
            }

            if (slot.Position__c == null) {
                errors.add('Every rotation slot must have a position.');
            } else if (positions.contains(slot.Position__c)) {
                errors.add('Rotation slot positions must be unique.');
            } else {
                positions.add(slot.Position__c);
            }
        }

        if (assignedMembershipIds.size() != activeMembershipIds.size()) {
            errors.add('Every active membership must have exactly one rotation slot.');
        }
    }
}
