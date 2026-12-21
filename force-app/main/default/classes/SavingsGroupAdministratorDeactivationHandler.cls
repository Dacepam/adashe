public without sharing class SavingsGroupAdministratorDeactivationHandler implements Queueable {
    private Set<Id> deactivatedUserIds;

    public SavingsGroupAdministratorDeactivationHandler(Set<Id> userIds) {
        deactivatedUserIds = userIds == null ? new Set<Id>() : userIds.clone();
    }

    public static void clearAssignments(Set<Id> userIds) {
        if (userIds == null || userIds.isEmpty()) return;
        System.enqueueJob(new SavingsGroupAdministratorDeactivationHandler(userIds));
    }

    public void execute(QueueableContext context) {
        if (deactivatedUserIds.isEmpty()) return;
        List<Savings_Group__c> groups = [
            SELECT Id, Admin__c, Platform_Administrator__c
            FROM Savings_Group__c
            WHERE Admin__c IN :deactivatedUserIds
               OR Platform_Administrator__c IN :deactivatedUserIds
            WITH SYSTEM_MODE
        ];
        for (Savings_Group__c groupRecord : groups) {
            if (deactivatedUserIds.contains(groupRecord.Admin__c)) groupRecord.Admin__c = null;
            if (deactivatedUserIds.contains(groupRecord.Platform_Administrator__c)) groupRecord.Platform_Administrator__c = null;
        }
        if (!groups.isEmpty()) update groups;
    }
}