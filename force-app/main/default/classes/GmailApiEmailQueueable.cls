public without sharing class GmailApiEmailQueueable
    implements Queueable, Database.AllowsCallouts {

    private Id invitationId;
    private String recipient;
    private String subject;
    private String body;

    public GmailApiEmailQueueable(
        Id invitationId,
        String recipient,
        String subject,
        String body
    ) {
        this.invitationId = invitationId;
        this.recipient = recipient;
        this.subject = subject;
        this.body = body;
    }

    public void execute(QueueableContext context) {
        List<Member_Invitation__c> invitations = [
            SELECT Id, Status__c, Email_Delivery_Status__c
            FROM Member_Invitation__c
            WHERE Id = :invitationId
            WITH SYSTEM_MODE
            LIMIT 1
        ];

        if (invitations.isEmpty()) {
            return;
        }

        Member_Invitation__c invitation = invitations[0];

        if (invitation.Status__c != 'Pending' ||
            invitation.Email_Delivery_Status__c == 'Sent') {
            return;
        }

        GmailApiEmailService.EmailResult result;
        String deliveryError;

        try {
            result = GmailApiEmailService.sendEmail(
                recipient,
                subject,
                body
            );
        } catch (Exception ex) {
            deliveryError = ex.getMessage();
        }

        if (result != null) {
            invitation.Email_Delivery_Status__c = 'Sent';
            invitation.Gmail_Message_Id__c = result.messageId;
            invitation.Email_Sent_At__c = System.now();
            invitation.Email_Delivery_Error__c = null;
        } else {
            invitation.Email_Delivery_Status__c = 'Failed';
            invitation.Email_Delivery_Error__c = truncateError(deliveryError);
        }

        update as system invitation;
    }

    private static String truncateError(String value) {
        if (value == null) {
            return 'Unknown Gmail API error.';
        }
        return value.length() > 30000
            ? value.substring(0, 30000)
            : value;
    }
}
