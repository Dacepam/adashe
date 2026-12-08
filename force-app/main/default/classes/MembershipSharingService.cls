public without sharing class MembershipSharingService {

    public static void syncGroups(Set<Id> groupIds) {
        if (groupIds == null || groupIds.isEmpty()) {
            return;
        }

        Set<String> desiredKeys = new Set<String>();
        Map<String, Savings_Group__Share> desiredShares =
            new Map<String, Savings_Group__Share>();

        // Rebuild the desired access list from every active membership
        // in the affected groups.
        for (Membership__c membership : [
            SELECT Id, Savings_Group__c, Member__r.User__c
            FROM Membership__c
            WHERE Savings_Group__c IN :groupIds
            AND Status__c = 'Active'
            AND Member__r.User__c != null
        ]) {
            Id groupId = membership.Savings_Group__c;
            Id userId = membership.Member__r.User__c;
            String key = String.valueOf(groupId) + ':' + String.valueOf(userId);

            desiredKeys.add(key);

            if (!desiredShares.containsKey(key)) {
                desiredShares.put(key, new Savings_Group__Share(
                    ParentId = groupId,
                    UserOrGroupId = userId,
                    AccessLevel = 'Read',
                    RowCause =
                        Schema.Savings_Group__Share.RowCause.Group_Membership_Access__c
                ));
            }
        }

        List<Savings_Group__Share> existingShares = [
            SELECT Id, ParentId, UserOrGroupId
            FROM Savings_Group__Share
            WHERE ParentId IN :groupIds
            AND RowCause = 'Group_Membership_Access__c'
        ];

        List<Savings_Group__Share> sharesToDelete =
            new List<Savings_Group__Share>();

        for (Savings_Group__Share existing : existingShares) {
            String key =
                String.valueOf(existing.ParentId) + ':' +
                String.valueOf(existing.UserOrGroupId);

            if (desiredKeys.contains(key)) {
                desiredKeys.remove(key);
                desiredShares.remove(key);
            } else {
                sharesToDelete.add(existing);
            }
        }

        if (!sharesToDelete.isEmpty()) {
            delete sharesToDelete;
        }

        if (!desiredShares.isEmpty()) {
            insert desiredShares.values();
        }
    }

    public static void syncGroupsForMembers(Set<Id> memberIds) {
        if (memberIds == null || memberIds.isEmpty()) {
            return;
        }

        Set<Id> groupIds = new Set<Id>();

        for (Membership__c membership : [
            SELECT Savings_Group__c
            FROM Membership__c
            WHERE Member__c IN :memberIds
        ]) {
            groupIds.add(membership.Savings_Group__c);
        }

        syncGroups(groupIds);
    }
}
