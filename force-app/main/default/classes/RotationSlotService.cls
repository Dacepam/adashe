public with sharing class RotationSlotService {
    public class AssignmentInput {
        @AuraEnabled public Id membershipId { get; set; }
        @AuraEnabled public Integer position { get; set; }
        @AuraEnabled public Date payoutDate { get; set; }
    }

    public class MembershipOption {
        @AuraEnabled public Id membershipId;
        @AuraEnabled public String memberName;
        @AuraEnabled public Integer position;
        @AuraEnabled public Date payoutDate;
    }

    public static List<MembershipOption> getActiveMemberships(Id cycleId) {
        Savings_Cycle__c cycle = getAdminDraftRotatingCycle(cycleId);

        List<Membership__c> memberships = [
            SELECT Id, Member__r.Name
            FROM Membership__c
            WHERE Savings_Group__c = :cycle.Savings_Group__c
            AND Status__c = 'Active'
            ORDER BY Member__r.Name
        ];

        Map<Id, Rotation_Slot__c> existingByMembership =
            new Map<Id, Rotation_Slot__c>();

        for (Rotation_Slot__c slot : [
            SELECT Id, Membership__c, Position__c, Payout_Date__c
            FROM Rotation_Slot__c
            WHERE Savings_Cycle__c = :cycleId
        ]) {
            if (slot.Membership__c != null) {
                existingByMembership.put(slot.Membership__c, slot);
            }
        }

        List<MembershipOption> result = new List<MembershipOption>();

        for (Membership__c membership : memberships) {
            MembershipOption option = new MembershipOption();
            option.membershipId = membership.Id;
            option.memberName = membership.Member__r.Name;

            Rotation_Slot__c existing = existingByMembership.get(membership.Id);
            if (existing != null) {
                option.position = existing.Position__c == null
                    ? null : existing.Position__c.intValue();
                option.payoutDate = existing.Payout_Date__c;
            }

            result.add(option);
        }

        return result;
    }

    public static void assignSlots(
        Id cycleId,
        List<AssignmentInput> assignments
    ) {
        Savings_Cycle__c cycle = getAdminDraftRotatingCycle(cycleId);

        if (assignments == null || assignments.isEmpty()) {
            throw new AuraHandledException(
                'Provide a rotation position for every active membership.'
            );
        }

        Set<Id> activeMembershipIds = new Set<Id>();
        for (Membership__c membership : [
            SELECT Id
            FROM Membership__c
            WHERE Savings_Group__c = :cycle.Savings_Group__c
            AND Status__c = 'Active'
        ]) {
            activeMembershipIds.add(membership.Id);
        }

        if (activeMembershipIds.isEmpty()) {
            throw new AuraHandledException(
                'The rotating group has no active memberships.'
            );
        }

        Map<Id, AssignmentInput> byMembership =
            new Map<Id, AssignmentInput>();
        Set<Integer> positions = new Set<Integer>();

        for (AssignmentInput assignment : assignments) {
            if (assignment == null || assignment.membershipId == null ||
                assignment.position == null || assignment.position <= 0) {
                throw new AuraHandledException(
                    'Every assignment requires a membership and a positive position.'
                );
            }

            if (!activeMembershipIds.contains(assignment.membershipId)) {
                throw new AuraHandledException(
                    'A rotation assignment references a membership that is not active in this group.'
                );
            }

            if (byMembership.containsKey(assignment.membershipId)) {
                throw new AuraHandledException(
                    'A membership cannot have more than one rotation position.'
                );
            }

            if (positions.contains(assignment.position)) {
                throw new AuraHandledException(
                    'Rotation positions must be unique.'
                );
            }

            byMembership.put(assignment.membershipId, assignment);
            positions.add(assignment.position);
        }

        if (byMembership.size() != activeMembershipIds.size()) {
            throw new AuraHandledException(
                'The rotation order must include every active membership exactly once.'
            );
        }

        Map<Id, Rotation_Slot__c> existingByMembership =
            new Map<Id, Rotation_Slot__c>();

        List<Rotation_Slot__c> staleSlots = new List<Rotation_Slot__c>();

        for (Rotation_Slot__c slot : [
            SELECT Id, Membership__c
            FROM Rotation_Slot__c
            WHERE Savings_Cycle__c = :cycleId
        ]) {
            if (slot.Membership__c != null &&
                activeMembershipIds.contains(slot.Membership__c)) {
                existingByMembership.put(slot.Membership__c, slot);
            } else {
                staleSlots.add(slot);
            }
        }

        List<Rotation_Slot__c> toInsert = new List<Rotation_Slot__c>();
        List<Rotation_Slot__c> toUpdate = new List<Rotation_Slot__c>();

        for (Id membershipId : byMembership.keySet()) {
            AssignmentInput input = byMembership.get(membershipId);
            Rotation_Slot__c slot = existingByMembership.get(membershipId);

            if (slot == null) {
                slot = new Rotation_Slot__c(
                    Savings_Cycle__c = cycleId,
                    Membership__c = membershipId
                );
                toInsert.add(slot);
            } else {
                toUpdate.add(slot);
            }

            slot.Position__c = input.position;
            slot.Payout_Date__c = input.payoutDate;
        }

        Savepoint sp = Database.setSavepoint();

        try {
            if (!staleSlots.isEmpty()) {
                delete staleSlots;
            }
            if (!toUpdate.isEmpty()) {
                update toUpdate;
            }
            if (!toInsert.isEmpty()) {
                insert toInsert;
            }
        } catch (Exception e) {
            Database.rollback(sp);
            throw new AuraHandledException(
                'Rotation assignment failed: ' + e.getMessage()
            );
        }
    }

    private static Savings_Cycle__c getAdminDraftRotatingCycle(Id cycleId) {
        if (cycleId == null) {
            throw new AuraHandledException('A Savings Cycle ID is required.');
        }

        Savings_Cycle__c cycle = [
            SELECT Id, Status__c, Savings_Group__c,
                   Savings_Group__r.Group_Type__c,
                   Savings_Group__r.Admin__c
            FROM Savings_Cycle__c
            WHERE Id = :cycleId
            LIMIT 1
            FOR UPDATE
        ];

        if (cycle.Savings_Group__r.Admin__c != UserInfo.getUserId()) {
            throw new AuraHandledException(
                'You are not authorized to manage this rotation.'
            );
        }

        if (cycle.Savings_Group__r.Group_Type__c != 'Rotating') {
            throw new AuraHandledException(
                'Rotation slots can only be managed for Rotating groups.'
            );
        }

        if (cycle.Status__c != 'Draft') {
            throw new AuraHandledException(
                'Rotation assignments can only be changed while the cycle is Draft.'
            );
        }

        return cycle;
    }
}
