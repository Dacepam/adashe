public without sharing class PlatformGroupAllocationController {
    public class GroupOption {
        @AuraEnabled public Id groupId { get; set; }
        @AuraEnabled public String groupName { get; set; }
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public Id administratorId { get; set; }
        @AuraEnabled public String administratorName { get; set; }
    }
    public class AdministratorOption {
        @AuraEnabled public Id userId { get; set; }
        @AuraEnabled public String userName { get; set; }
    }

    @AuraEnabled(cacheable=true)
    public static List<GroupOption> getGroups() {
        requireSuperAdmin();
        List<GroupOption> result = new List<GroupOption>();
        for (Savings_Group__c groupRecord : [
            SELECT Id, Name, Status__c, Platform_Administrator__c,
                   Platform_Administrator__r.Name
            FROM Savings_Group__c
            WITH SYSTEM_MODE
            ORDER BY Name
            LIMIT 500
        ]) {
            GroupOption row = new GroupOption();
            row.groupId = groupRecord.Id;
            row.groupName = groupRecord.Name;
            row.status = groupRecord.Status__c;
            row.administratorId = groupRecord.Platform_Administrator__c;
            row.administratorName = groupRecord.Platform_Administrator__r == null
                ? null : groupRecord.Platform_Administrator__r.Name;
            result.add(row);
        }
        return result;
    }

    @AuraEnabled(cacheable=true)
    public static List<AdministratorOption> getAdministrators() {
        requireSuperAdmin();
        Set<Id> platformAdminIds = new Set<Id>();
        Set<Id> portalDashboardIds = new Set<Id>();
        Datetime currentTime = System.now();
        for (PermissionSetAssignment assignment : [
            SELECT AssigneeId, PermissionSet.Name
            FROM PermissionSetAssignment
            WHERE PermissionSet.Name IN (
                'Adashe_Platform_Admin', 'Adashe_Portal_Dashboard'
            )
              AND (ExpirationDate = null OR ExpirationDate > :currentTime)
            WITH SYSTEM_MODE
        ]) {
            if (!String.valueOf(assignment.AssigneeId).startsWith('005')) {
                continue;
            }
            if (assignment.PermissionSet.Name == 'Adashe_Platform_Admin') {
                platformAdminIds.add(assignment.AssigneeId);
            } else if (assignment.PermissionSet.Name == 'Adashe_Portal_Dashboard') {
                portalDashboardIds.add(assignment.AssigneeId);
            }
        }
        platformAdminIds.retainAll(portalDashboardIds);
        Set<Id> candidateIds = platformAdminIds;
        List<AdministratorOption> result = new List<AdministratorOption>();
        if (candidateIds.isEmpty()) return result;
        for (User userRecord : [
            SELECT Id, Name
            FROM User
            WHERE Id IN :candidateIds
              AND IsActive = true
            WITH SYSTEM_MODE
            ORDER BY Name
        ]) {
            AdministratorOption row = new AdministratorOption();
            row.userId = userRecord.Id;
            row.userName = userRecord.Name;
            result.add(row);
        }
        return result;
    }

    @AuraEnabled
    public static void assignAdministrator(Id groupId, Id administratorId) {
        requireSuperAdmin();
        if (groupId == null) {
            throw new AuraHandledException('Select a savings group.');
        }
        if (administratorId != null) {
            Datetime currentTime = System.now();
            Set<String> requiredPermissionNames = new Set<String>();
            for (PermissionSetAssignment assignment : [
                SELECT PermissionSet.Name
                FROM PermissionSetAssignment
                WHERE AssigneeId = :administratorId
                  AND PermissionSet.Name IN (
                      'Adashe_Platform_Admin', 'Adashe_Portal_Dashboard'
                  )
                  AND (ExpirationDate = null OR ExpirationDate > :currentTime)
                WITH SYSTEM_MODE
            ]) {
                requiredPermissionNames.add(assignment.PermissionSet.Name);
            }
            List<User> activeUsers = [
                SELECT Id
                FROM User
                WHERE Id = :administratorId
                  AND IsActive = true
                WITH SYSTEM_MODE
                LIMIT 1
            ];
            if (!requiredPermissionNames.contains('Adashe_Platform_Admin') ||
                !requiredPermissionNames.contains('Adashe_Portal_Dashboard') ||
                activeUsers.isEmpty()) {
                throw new AuraHandledException(
                    'The selected user must be active and assigned both Adashe Platform Admin and Adashe Portal Dashboard permission sets.'
                );
            }
        }
        List<Savings_Group__c> groups = [
            SELECT Id, Platform_Administrator__c
            FROM Savings_Group__c
            WHERE Id = :groupId
            WITH SYSTEM_MODE
            LIMIT 1
            FOR UPDATE
        ];
        if (groups.isEmpty()) {
            throw new AuraHandledException('The selected savings group is unavailable.');
        }
        if (groups[0].Platform_Administrator__c == administratorId) {
            MembershipSharingService.syncGroups(new Set<Id>{ groupId });
            return;
        }
        Database.update(
            new Savings_Group__c(
                Id = groupId,
                Platform_Administrator__c = administratorId
            ),
            AccessLevel.SYSTEM_MODE
        );
    }

    private static void requireSuperAdmin() {
        if (!FeatureManagement.checkPermission('Adashe_Platform_Super_Admin')) {
            throw new AuraHandledException(
                'Only an authorized platform super administrator can allocate groups.'
            );
        }
        User currentUser = [
            SELECT IsActive, UserType
            FROM User
            WHERE Id = :UserInfo.getUserId()
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        if (!currentUser.IsActive || currentUser.UserType != 'Standard') {
            throw new AuraHandledException(
                'Platform group allocation is restricted to active internal staff.'
            );
        }
    }
}