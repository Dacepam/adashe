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
    public static void updateStatus(
        Id contributionId,
        String newStatus
    ) {
        ContributionPaymentService.updateStatus(
            contributionId, newStatus
        );
    }

    @AuraEnabled
    public static Ledger_Entry__c payFromWallet(
        Id contributionId,
        Date paymentDate
    ) {
        return WalletContributionPaymentService.payContribution(
            contributionId, paymentDate
        );
    }
}
