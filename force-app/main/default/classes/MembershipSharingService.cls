public without sharing class MembershipSharingService {
    public static void syncGroups(Set<Id> groupIds) {
        syncGroups(groupIds, new Set<Id>());
    }

    public static void syncGroups(Set<Id> groupIds, Set<Id> additionalMemberIds) {
        if (groupIds == null) groupIds = new Set<Id>();
        if (additionalMemberIds == null) additionalMemberIds = new Set<Id>();
        if (groupIds.isEmpty()) {
            syncChairmanMemberSharesForMembers(additionalMemberIds);
            return;
        }

        Map<String, Savings_Group__Share> memberShares =
            new Map<String, Savings_Group__Share>();

        for (Membership__c m : [
            SELECT Savings_Group__c, Member__r.User__c
            FROM Membership__c
            WHERE Savings_Group__c IN :groupIds
              AND Status__c = 'Active'
              AND Member__r.User__c != null
        ]) {
            String key = String.valueOf(m.Savings_Group__c) + ':' +
                String.valueOf(m.Member__r.User__c);
            if (!memberShares.containsKey(key)) {
                memberShares.put(key, new Savings_Group__Share(
                    ParentId = m.Savings_Group__c,
                    UserOrGroupId = m.Member__r.User__c,
                    AccessLevel = 'Read',
                    RowCause = Schema.Savings_Group__Share.RowCause.Group_Membership_Access__c
                ));
            }
        }
        reconcileGroupShares(groupIds, 'Group_Membership_Access__c',
            memberShares, 'Read');

        Map<String, Savings_Group__Share> adminShares =
            new Map<String, Savings_Group__Share>();
        for (Savings_Group__c g : [
            SELECT Id, Admin__c, OwnerId FROM Savings_Group__c
            WHERE Id IN :groupIds AND Admin__c != null
        ]) {
            if (g.Admin__c == g.OwnerId) continue;
            String key = String.valueOf(g.Id) + ':' + String.valueOf(g.Admin__c);
            adminShares.put(key, new Savings_Group__Share(
                ParentId = g.Id,
                UserOrGroupId = g.Admin__c,
                AccessLevel = 'Edit',
                RowCause = Schema.Savings_Group__Share.RowCause.Group_Admin_Access__c
            ));
        }
        reconcileGroupShares(groupIds, 'Group_Admin_Access__c',
            adminShares, 'Edit');

        Set<Id> affectedMemberIds = new Set<Id>();
        affectedMemberIds.addAll(additionalMemberIds);
        for (Membership__c membership : [
            SELECT Member__c
            FROM Membership__c
            WHERE Savings_Group__c IN :groupIds
        ]) {
            affectedMemberIds.add(membership.Member__c);
        }
        syncChairmanMemberSharesForMembers(affectedMemberIds);
    }

    private static void reconcileGroupShares(
        Set<Id> groupIds, String rowCause,
        Map<String, Savings_Group__Share> desired, String accessLevel
    ) {
        List<Savings_Group__Share> toDelete = new List<Savings_Group__Share>();
        List<Savings_Group__Share> toUpdate = new List<Savings_Group__Share>();
        for (Savings_Group__Share existing : [
            SELECT Id, ParentId, UserOrGroupId, AccessLevel
            FROM Savings_Group__Share
            WHERE ParentId IN :groupIds AND RowCause = :rowCause
        ]) {
            String key = String.valueOf(existing.ParentId) + ':' +
                String.valueOf(existing.UserOrGroupId);
            if (!desired.containsKey(key)) {
                toDelete.add(existing);
            } else {
                desired.remove(key);
                if (existing.AccessLevel != accessLevel) {
                    existing.AccessLevel = accessLevel;
                    toUpdate.add(existing);
                }
            }
        }
        if (!toDelete.isEmpty()) delete toDelete;
        if (!toUpdate.isEmpty()) update toUpdate;
        if (!desired.isEmpty()) insert desired.values();
    }

    public static void syncMemberShares(Set<Id> memberIds) {
        if (memberIds == null || memberIds.isEmpty()) return;
        Map<String, Member__Share> desired = new Map<String, Member__Share>();
        for (Member__c m : [
            SELECT Id, User__c, OwnerId FROM Member__c
            WHERE Id IN :memberIds AND User__c != null
        ]) {
            if (m.User__c == m.OwnerId) continue;
            String key = String.valueOf(m.Id) + ':' + String.valueOf(m.User__c);
            desired.put(key, new Member__Share(
                ParentId = m.Id,
                UserOrGroupId = m.User__c,
                AccessLevel = 'Read',
                RowCause = Schema.Member__Share.RowCause.Portal_Member_Access__c
            ));
        }
        List<Member__Share> toDelete = new List<Member__Share>();
        for (Member__Share existing : [
            SELECT Id, ParentId, UserOrGroupId FROM Member__Share
            WHERE ParentId IN :memberIds AND RowCause = 'Portal_Member_Access__c'
        ]) {
            String key = String.valueOf(existing.ParentId) + ':' +
                String.valueOf(existing.UserOrGroupId);
            if (desired.containsKey(key)) desired.remove(key);
            else toDelete.add(existing);
        }
        if (!toDelete.isEmpty()) delete toDelete;
        if (!desired.isEmpty()) insert desired.values();
    }

    public static void syncGroupsForMembers(Set<Id> memberIds) {
        if (memberIds == null || memberIds.isEmpty()) return;
        syncMemberShares(memberIds);
        Set<Id> groupIds = new Set<Id>();
        for (Membership__c m : [
            SELECT Savings_Group__c FROM Membership__c WHERE Member__c IN :memberIds
        ]) groupIds.add(m.Savings_Group__c);
        syncGroups(groupIds, memberIds);
    }

    public static void syncChairmanMemberSharesForMembers(Set<Id> memberIds) {
        if (memberIds == null || memberIds.isEmpty()) return;

        Map<String, Member__Share> desired = new Map<String, Member__Share>();
        for (Membership__c membership : [
            SELECT Member__c, Member__r.OwnerId, Savings_Group__c,
                   Savings_Group__r.Admin__c
            FROM Membership__c
            WHERE Member__c IN :memberIds
              AND Status__c = 'Active'
              AND Savings_Group__r.Admin__c != null
        ]) {
            Id chairmanId = membership.Savings_Group__r.Admin__c;
            if (chairmanId == membership.Member__r.OwnerId) continue;
            String key = String.valueOf(membership.Member__c) + ':' +
                String.valueOf(chairmanId);
            if (!desired.containsKey(key)) {
                desired.put(key, new Member__Share(
                    ParentId = membership.Member__c,
                    UserOrGroupId = chairmanId,
                    AccessLevel = 'Read',
                    RowCause = Schema.Member__Share.RowCause.Group_Chairman_Access__c
                ));
            }
        }

        List<Member__Share> existingShares = [
            SELECT Id, ParentId, UserOrGroupId, AccessLevel
            FROM Member__Share
            WHERE ParentId IN :memberIds
              AND RowCause = 'Group_Chairman_Access__c'
        ];
        List<Member__Share> toDelete = new List<Member__Share>();
        List<Member__Share> toUpdate = new List<Member__Share>();
        for (Member__Share existing : existingShares) {
            String key = String.valueOf(existing.ParentId) + ':' +
                String.valueOf(existing.UserOrGroupId);
            if (!desired.containsKey(key)) {
                toDelete.add(existing);
            } else {
                desired.remove(key);
                if (existing.AccessLevel != 'Read') {
                    existing.AccessLevel = 'Read';
                    toUpdate.add(existing);
                }
            }
        }
        if (!toDelete.isEmpty()) delete toDelete;
        if (!toUpdate.isEmpty()) update toUpdate;
        if (!desired.isEmpty()) insert desired.values();
    }
}
