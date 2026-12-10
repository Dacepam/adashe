public without sharing class PayoutNotificationJob implements Queueable {
    private Id payoutId;
    public PayoutNotificationJob(Id payoutId) {
        this.payoutId = payoutId;
    }
    public void execute(QueueableContext context) {
        try {
            CycleNotificationService.notifyPayoutPaid(payoutId);
        } catch (Exception ignored) {
            // Notification failures remain retryable and never reverse a settled payout.
        }
    }
}