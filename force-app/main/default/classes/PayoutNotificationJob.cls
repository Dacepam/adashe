public without sharing class PayoutNotificationJob implements Queueable {
    private Id payoutId;
    public PayoutNotificationJob(Id payoutId) {
        this.payoutId = payoutId;
    }
    public void execute(QueueableContext context) {
        try {
            CycleNotificationService.notifyPayoutPaid(payoutId);
        } catch (Exception error) {
            try {
                update new Payout__c(
                    Id = payoutId,
                    Notification_Error__c = error.getMessage()
                );
            } catch (Exception ignored) {
                // Notification logging must not affect a settled payout.
            }
        }
    }
}