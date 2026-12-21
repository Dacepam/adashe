public without sharing class MembershipSharingService {
    public static void syncGroups(Set<Id> groupIds) {
        syncGroups(groupIds, new Set<Id>());
    }

    public static void syncGroups(Set<Id> groupIds, Set<Id> additionalMemberIds) {
        Set<Id> scopedGroupIds = groupIds == null ? new Set<Id>() : groupIds.clone();
        Set<Id> affectedMemberIds = additionalMemberIds == null
            ? new Set<Id>() : additionalMemberIds.clone();
        scopedGroupIds.remove(null);
        affectedMemberIds.remove(null);

        if (scopedGroupIds.isEmpty()) {
            syncChairmanMemberSharesForMembers(affectedMemberIds);
            PlatformAdministratorSharingService.syncGroups(
                scopedGroupIds, affectedMemberIds
            );
            return;
        }

        Map<String, Savings_Group__Share> desiredMemberGroupShares =
            new Map<String, Savings_Group__Share>();
        Map<String, Member__Share> desiredChairmanMemberShares =
            new Map<String, Member__Share>();
        Map<String, Member__Share> desiredPlatformAdminMemberShares =
            new Map<String, Member__Share>();

        // One membership read supplies both group-member shares and chairman
        // roster shares. It also identifies every member whose chairman share
        // must be reconciled, avoiding two additional membership queries.
        for (Membership__c membership : [
            SELECT Member__c, Status__c, Savings_Group__c,
                   Member__r.User__c, Member__r.OwnerId,
                   Savings_Group__r.Admin__c,
                   Savings_Group__r.Platform_Administrator__c
            FROM Membership__c
            WHERE Savings_Group__c IN :scopedGroupIds
               OR Member__c IN :affectedMemberIds
        ]) {
            if (scopedGroupIds.contains(membership.Savings_Group__c)) {
                affectedMemberIds.add(membership.Member__c);

                if (membership.Status__c == 'Active'
                    && membership.Member__r.User__c != null) {
                    String groupShareKey = String.valueOf(membership.Savings_Group__c)
                        + ':' + String.valueOf(membership.Member__r.User__c);
                    if (!desiredMemberGroupShares.containsKey(groupShareKey)) {
                        desiredMemberGroupShares.put(groupShareKey, new Savings_Group__Share(
                            ParentId = membership.Savings_Group__c,
                            UserOrGroupId = membership.Member__r.User__c,
                            AccessLevel = 'Read',
                            RowCause = Schema.Savings_Group__Share.RowCause.Group_Membership_Access__c
                        ));
                    }
                }
            }

            if (membership.Status__c == 'Active'
                && membership.Savings_Group__r.Admin__c != null
                && membership.Savings_Group__r.Admin__c != membership.Member__r.OwnerId) {
                Id chairmanId = membership.Savings_Group__r.Admin__c;
                String chairmanShareKey = String.valueOf(membership.Member__c)
                    + ':' + String.valueOf(chairmanId);
                if (!desiredChairmanMemberShares.containsKey(chairmanShareKey)) {
                    desiredChairmanMemberShares.put(chairmanShareKey, new Member__Share(
                        ParentId = membership.Member__c,
                        UserOrGroupId = chairmanId,
                        AccessLevel = 'Read',
                        RowCause = Schema.Member__Share.RowCause.Group_Chairman_Access__c
                    ));
                }
            }

            Id platformAdministratorId =
                membership.Savings_Group__r.Platform_Administrator__c;
            if (membership.Status__c == 'Active'
                && platformAdministratorId != null
                && platformAdministratorId != membership.Member__r.OwnerId) {
                String platformShareKey = String.valueOf(membership.Member__c)
                    + ':' + String.valueOf(platformAdministratorId);
                if (!desiredPlatformAdminMemberShares.containsKey(platformShareKey)) {
                    Member__Share platformShare = new Member__Share(
                        ParentId = membership.Member__c,
                        UserOrGroupId = platformAdministratorId,
                        AccessLevel = 'Read'
                    );
                    platformShare.put('RowCause', 'Group_Platform_Admin_Access__c');
                    desiredPlatformAdminMemberShares.put(platformShareKey, platformShare);
                }
            }
        }

        reconcileGroupShares(
            scopedGroupIds, 'Group_Membership_Access__c',
            desiredMemberGroupShares, 'Read'
        );

        Map<String, Savings_Group__Share> desiredAdminShares =
            new Map<String, Savings_Group__Share>();
        Map<String, Savings_Group__Share> desiredPlatformAdminShares =
            new Map<String, Savings_Group__Share>();
        for (Savings_Group__c groupRecord : [
            SELECT Id, Admin__c, Platform_Administrator__c, OwnerId
            FROM Savings_Group__c
            WHERE Id IN :scopedGroupIds
        ]) {
            if (groupRecord.Admin__c != null
                && groupRecord.Admin__c != groupRecord.OwnerId) {
                String chairmanKey = String.valueOf(groupRecord.Id) + ':'
                    + String.valueOf(groupRecord.Admin__c);
                desiredAdminShares.put(chairmanKey, new Savings_Group__Share(
                    ParentId = groupRecord.Id,
                    UserOrGroupId = groupRecord.Admin__c,
                    AccessLevel = 'Edit',
                    RowCause = Schema.Savings_Group__Share.RowCause.Group_Admin_Access__c
                ));
            }
            if (groupRecord.Platform_Administrator__c != null
                && groupRecord.Platform_Administrator__c != groupRecord.OwnerId) {
                String platformKey = String.valueOf(groupRecord.Id) + ':'
                    + String.valueOf(groupRecord.Platform_Administrator__c);
                Savings_Group__Share platformShare = new Savings_Group__Share(
                    ParentId = groupRecord.Id,
                    UserOrGroupId = groupRecord.Platform_Administrator__c,
                    AccessLevel = 'Read'
                );
                platformShare.put('RowCause', 'Group_Platform_Admin_Access__c');
                desiredPlatformAdminShares.put(platformKey, platformShare);
            }
        }
        reconcileGroupShares(
            scopedGroupIds, 'Group_Admin_Access__c',
            desiredAdminShares, 'Edit'
        );
        reconcileGroupShares(
            scopedGroupIds, 'Group_Platform_Admin_Access__c',
            desiredPlatformAdminShares, 'Read'
        );

        if (!affectedMemberIds.isEmpty()) {
            reconcileChairmanMemberShares(
                affectedMemberIds, desiredChairmanMemberShares
            );
            reconcilePlatformAdministratorMemberShares(
                affectedMemberIds, desiredPlatformAdminMemberShares
            );
        }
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
            String key = String.valueOf(existing.ParentId) + ':'
                + String.valueOf(existing.UserOrGroupId);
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

    private static void reconcilePlatformAdministratorMemberShares(
        Set<Id> memberIds, Map<String, Member__Share> desired
    ) {
        List<Member__Share> toDelete = new List<Member__Share>();
        List<Member__Share> toUpdate = new List<Member__Share>();
        for (Member__Share existing : [
            SELECT Id, ParentId, UserOrGroupId, AccessLevel
            FROM Member__Share
            WHERE ParentId IN :memberIds
              AND RowCause = 'Group_Platform_Admin_Access__c'
        ]) {
            String key = String.valueOf(existing.ParentId) + ':'
                + String.valueOf(existing.UserOrGroupId);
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

    public static void syncMemberShares(Set<Id> memberIds) {
        if (memberIds == null || memberIds.isEmpty()) return;
        Map<String, Member__Share> desired = new Map<String, Member__Share>();
        for (Member__c memberRecord : [
            SELECT Id, User__c, OwnerId
            FROM Member__c
            WHERE Id IN :memberIds AND User__c != null
        ]) {
            if (memberRecord.User__c == memberRecord.OwnerId) continue;
            String key = String.valueOf(memberRecord.Id) + ':'
                + String.valueOf(memberRecord.User__c);
            desired.put(key, new Member__Share(
                ParentId = memberRecord.Id,
                UserOrGroupId = memberRecord.User__c,
                AccessLevel = 'Read',
                RowCause = Schema.Member__Share.RowCause.Portal_Member_Access__c
            ));
        }

        List<Member__Share> toDelete = new List<Member__Share>();
        for (Member__Share existing : [
            SELECT Id, ParentId, UserOrGroupId
            FROM Member__Share
            WHERE ParentId IN :memberIds
              AND RowCause = 'Portal_Member_Access__c'
        ]) {
            String key = String.valueOf(existing.ParentId) + ':'
                + String.valueOf(existing.UserOrGroupId);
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
        for (Membership__c membership : [
            SELECT Savings_Group__c
            FROM Membership__c
            WHERE Member__c IN :memberIds
        ]) {
            if (membership.Savings_Group__c != null) {
                groupIds.add(membership.Savings_Group__c);
            }
        }
        // A newly created Member without a linked User and without memberships
        // has no group or administrator shares to reconcile. Avoid the empty-scope
        // path, which otherwise repeats chairman/platform-admin share queries.
        if (!groupIds.isEmpty()) {
            syncGroups(groupIds, memberIds);
        }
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
            String key = String.valueOf(membership.Member__c) + ':'
                + String.valueOf(chairmanId);
            if (!desired.containsKey(key)) {
                desired.put(key, new Member__Share(
                    ParentId = membership.Member__c,
                    UserOrGroupId = chairmanId,
                    AccessLevel = 'Read',
                    RowCause = Schema.Member__Share.RowCause.Group_Chairman_Access__c
                ));
            }
        }
        reconcileChairmanMemberShares(memberIds, desired);
    }

    private static void reconcileChairmanMemberShares(
        Set<Id> memberIds, Map<String, Member__Share> desired
    ) {
        List<Member__Share> toDelete = new List<Member__Share>();
        List<Member__Share> toUpdate = new List<Member__Share>();
        for (Member__Share existing : [
            SELECT Id, ParentId, UserOrGroupId, AccessLevel
            FROM Member__Share
            WHERE ParentId IN :memberIds
              AND RowCause = 'Group_Chairman_Access__c'
        ]) {
            String key = String.valueOf(existing.ParentId) + ':'
                + String.valueOf(existing.UserOrGroupId);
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
