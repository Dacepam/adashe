public without sharing class GroupOperationAuthorization {
    public static void requireAdministrator(Id groupId) {
        if (groupId == null) throw new AuraHandledException('A savings group is required.');
        if (FeatureManagement.checkPermission('Adashe_Platform_Admin')) return;
        List<Savings_Group__c> groups = [
            SELECT Admin__c FROM Savings_Group__c
            WHERE Id = :groupId WITH SYSTEM_MODE LIMIT 1
        ];
        if (groups.isEmpty() || groups[0].Admin__c != UserInfo.getUserId()) {
            throw new AuraHandledException('You are not authorized to manage this savings group.');
        }
    }
}
