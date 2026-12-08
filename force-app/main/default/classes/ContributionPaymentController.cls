public with sharing class ContributionPaymentController {
    @AuraEnabled
    public static void recordPayment(
        Id contributionId,
        Decimal amountPaid,
        Date paidDate
    ) {
        ContributionPaymentService.recordPayment(
            contributionId, amountPaid, paidDate
        );
    }

    @AuraEnabled
    public static void updateStatus(Id contributionId, String newStatus) {
        ContributionPaymentService.updateStatus(contributionId, newStatus);
    }
}
