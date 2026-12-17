public with sharing class CycleOperationsController {
    public class NotificationRetryResponse {
        @AuraEnabled public Boolean success { get; set; }
        @AuraEnabled public String message { get; set; }
    }

    private static void assertGroupAdmin(Id groupId) {
        GroupOperationAuthorization.requireAdministrator(groupId);
    }

    @AuraEnabled
    public static List<Payout__c> closeCycle(Id cycleId) {
        if (cycleId == null) throw new AuraHandledException('A Savings Cycle ID is required.');
        Savings_Cycle__c cycle = [
            SELECT Id, Savings_Group__c FROM Savings_Cycle__c WHERE Id = :cycleId WITH SYSTEM_MODE LIMIT 1
        ];
        assertGroupAdmin(cycle.Savings_Group__c);
        return CycleCloseoutService.closeCycle(cycleId);
    }

    @AuraEnabled
    public static Payout__c settlePayout(Id payoutId) {
        if (payoutId == null) throw new AuraHandledException('A payout ID is required.');
        Payout__c payout = [
            SELECT Id, Savings_Cycle__r.Savings_Group__c
            FROM Payout__c WHERE Id = :payoutId WITH SYSTEM_MODE LIMIT 1
        ];
        assertGroupAdmin(payout.Savings_Cycle__r.Savings_Group__c);
        return PayoutSettlementService.settle(payoutId);
    }

    @AuraEnabled
    public static List<Payout__c> settleAllPayouts(Id cycleId) {
        if (cycleId == null) throw new AuraHandledException('A Savings Cycle ID is required.');
        Savings_Cycle__c cycle = [
            SELECT Id, Savings_Group__c FROM Savings_Cycle__c WHERE Id = :cycleId WITH SYSTEM_MODE LIMIT 1
        ];
        assertGroupAdmin(cycle.Savings_Group__c);
        return PayoutSettlementService.settleAll(cycleId);
    }

    @AuraEnabled
    public static NotificationRetryResponse retryPayoutNotification(Id payoutId) {
        if (payoutId == null) throw new AuraHandledException('A payout ID is required.');
        Payout__c payout = [
            SELECT Id, Savings_Cycle__r.Savings_Group__c
            FROM Payout__c WHERE Id = :payoutId WITH SYSTEM_MODE LIMIT 1
        ];
        assertGroupAdmin(payout.Savings_Cycle__r.Savings_Group__c);

        // The service rejects unpaid payouts and suppresses successful duplicates.
        CycleNotificationService.notifyPayoutPaid(payoutId);
        Payout__c notificationState = [
            SELECT Notification_Sent__c
            FROM Payout__c WHERE Id = :payoutId WITH SYSTEM_MODE LIMIT 1
        ];
        NotificationRetryResponse response = new NotificationRetryResponse();
        response.success = notificationState.Notification_Sent__c;
        response.message = response.success
            ? 'Payout notification sent successfully.'
            : 'Payout notification was not sent. Contact Adashe support if the issue continues.';
        return response;
    }

    @AuraEnabled(cacheable=true)
    public static CycleReportingService.CycleSummary getCycleSummary(Id cycleId) {
        return CycleReportingService.getCycleSummary(cycleId);
    }
}
