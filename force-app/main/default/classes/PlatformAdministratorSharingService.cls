/**
 * Reconciles group and member read shares for each group's designated
 * platform administrator. Shares are independent of chairman and member
 * shares so either assignment can be changed without disturbing the other.
 */
public without sharing class PlatformAdministratorSharingService {
    public static void syncGroups(Set<Id> groupIds, Set<Id> additionalMemberIds) {
        Set<Id> scopedGroupIds = groupIds == null ? new Set<Id>() : groupIds.clone();
        Set<Id> affectedMemberIds = additionalMemberIds == null
            ? new Set<Id>() : additionalMemberIds.clone();
        scopedGroupIds.remove(null);
        affectedMemberIds.remove(null);

        if (!scopedGroupIds.isEmpty()) {
            Map<String, Savings_Group__Share> desiredGroupShares =
                new Map<String, Savings_Group__Share>();
            for (Savings_Group__c groupRecord : [
                SELECT Id, OwnerId, Platform_Administrator__c
                FROM Savings_Group__c
                WHERE Id IN :scopedGroupIds
                WITH SYSTEM_MODE
            ]) {
                Id administratorId = groupRecord.Platform_Administrator__c;
                if (administratorId == null || administratorId == groupRecord.OwnerId) {
                    continue;
                }
                String key = String.valueOf(groupRecord.Id) + ':' +
                    String.valueOf(administratorId);
                Savings_Group__Share groupShare = new Savings_Group__Share(
                    ParentId = groupRecord.Id,
                    UserOrGroupId = administratorId,
                    AccessLevel = 'Read'
                );
                groupShare.put('RowCause', 'Group_Platform_Admin_Access__c');
                desiredGroupShares.put(key, groupShare);
            }
            reconcileGroupShares(scopedGroupIds, desiredGroupShares);
        }

        Map<String, Member__Share> desiredMemberShares =
            new Map<String, Member__Share>();
        if (!scopedGroupIds.isEmpty() || !affectedMemberIds.isEmpty()) {
            for (Membership__c membership : [
                SELECT Member__c, Status__c, Member__r.OwnerId,
                       Savings_Group__c,
                       Savings_Group__r.Platform_Administrator__c
                FROM Membership__c
                WHERE Savings_Group__c IN :scopedGroupIds
                   OR Member__c IN :affectedMemberIds
                WITH SYSTEM_MODE
            ]) {
                if (scopedGroupIds.contains(membership.Savings_Group__c)) {
                    affectedMemberIds.add(membership.Member__c);
                }
                Id administratorId =
                    membership.Savings_Group__r.Platform_Administrator__c;
                if (membership.Status__c != 'Active' ||
                    administratorId == null ||
                    administratorId == membership.Member__r.OwnerId) {
                    continue;
                }
                String key = String.valueOf(membership.Member__c) + ':' +
                    String.valueOf(administratorId);
                if (!desiredMemberShares.containsKey(key)) {
                    Member__Share memberShare = new Member__Share(
                        ParentId = membership.Member__c,
                        UserOrGroupId = administratorId,
                        AccessLevel = 'Read'
                    );
                    memberShare.put('RowCause', 'Group_Platform_Admin_Access__c');
                    desiredMemberShares.put(key, memberShare);
                }
            }
        }
        reconcileMemberShares(affectedMemberIds, desiredMemberShares);
    }

    private static void reconcileGroupShares(
        Set<Id> groupIds, Map<String, Savings_Group__Share> desired
    ) {
        List<Savings_Group__Share> toDelete = new List<Savings_Group__Share>();
        List<Savings_Group__Share> toUpdate = new List<Savings_Group__Share>();
        for (Savings_Group__Share existing : [
            SELECT Id, ParentId, UserOrGroupId, AccessLevel
            FROM Savings_Group__Share
            WHERE ParentId IN :groupIds
              AND RowCause = 'Group_Platform_Admin_Access__c'
            WITH SYSTEM_MODE
        ]) {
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

    private static void reconcileMemberShares(
        Set<Id> memberIds, Map<String, Member__Share> desired
    ) {
        if (memberIds.isEmpty()) return;
        List<Member__Share> toDelete = new List<Member__Share>();
        List<Member__Share> toUpdate = new List<Member__Share>();
        for (Member__Share existing : [
            SELECT Id, ParentId, UserOrGroupId, AccessLevel
            FROM Member__Share
            WHERE ParentId IN :memberIds
              AND RowCause = 'Group_Platform_Admin_Access__c'
            WITH SYSTEM_MODE
        ]) {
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