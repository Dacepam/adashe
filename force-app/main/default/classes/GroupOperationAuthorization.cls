public without sharing class GroupOperationAuthorization {
    public static void requireAdministrator(Id groupId) {
        if (groupId == null) {
            throw new AuraHandledException('A savings group is required.');
        }
        List<Savings_Group__c> groups = [
            SELECT Admin__c, Platform_Administrator__c
            FROM Savings_Group__c
            WHERE Id = :groupId
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        if (groups.isEmpty()) {
            throw new AuraHandledException('This savings group is unavailable.');
        }
        Savings_Group__c groupRecord = groups[0];
        Boolean chairmanAccess =
            FeatureManagement.checkPermission('Adashe_Chairman_Dashboard')
            && groupRecord.Admin__c == UserInfo.getUserId();
        Boolean platformAccess =
            FeatureManagement.checkPermission('Adashe_Platform_Admin')
            && groupRecord.Platform_Administrator__c == UserInfo.getUserId();
        if (!chairmanAccess && !platformAccess) {
            throw new AuraHandledException(
                'You are not authorized to access this savings group.'
            );
        }
    }

    public static void requireChairmanFinancialAuthority(Id groupId) {
        if (groupId == null) {
            throw new AuraHandledException('A savings group is required.');
        }

        List<Savings_Group__c> groups = [
            SELECT Admin__c
            FROM Savings_Group__c
            WHERE Id = :groupId
            WITH SYSTEM_MODE
            LIMIT 1
        ];

        if (groups.isEmpty()) {
            throw new AuraHandledException('This savings group is unavailable.');
        }

        if (!FeatureManagement.checkPermission('Adashe_Chairman_Dashboard')
            || groups[0].Admin__c != UserInfo.getUserId()) {
            throw new AuraHandledException(
                'Only the assigned chairman is authorized to perform this financial operation.'
            );
        }
    }
}