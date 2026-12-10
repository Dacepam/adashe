public without sharing class CycleNotificationService {
    public static Messaging.SendEmailResult[] notifyPayoutPaid(Id payoutId) {
        if (payoutId == null) throw new AuraHandledException('A payout ID is required.');
        Payout__c payout = [
            SELECT Id, Status__c, Total__c, Paid_Date__c, Payout_Key__c, Notification_Sent__c,
                   Membership__r.Member__r.Name, Membership__r.Member__r.Email__c,
                   Savings_Cycle__r.Name
            FROM Payout__c WHERE Id = :payoutId LIMIT 1 FOR UPDATE
        ];
        if (payout.Status__c != 'Paid') throw new AuraHandledException('Only a paid payout can trigger a payout notification.');
        if (payout.Notification_Sent__c) return new Messaging.SendEmailResult[0];
        String recipient = payout.Membership__r.Member__r.Email__c;
        if (String.isBlank(recipient)) return new Messaging.SendEmailResult[0];
        Messaging.SingleEmailMessage message = new Messaging.SingleEmailMessage();
        message.setToAddresses(new String[] { recipient });
        message.setSubject('Adashe payout completed');
        message.setPlainTextBody(
            'Hello ' + payout.Membership__r.Member__r.Name + ',\n\n' +
            'Your payout for savings cycle "' + payout.Savings_Cycle__r.Name +
            '" has been credited to your Adashe wallet. Amount: ' +
            String.valueOf(payout.Total__c) + '. Paid date: ' +
            String.valueOf(payout.Paid_Date__c) + '.\n\nAdashe'
        );
        message.setSaveAsActivity(false);
        Messaging.SendEmailResult[] results = Messaging.sendEmail(new Messaging.SingleEmailMessage[] { message });
        if (!results.isEmpty() && results[0].isSuccess()) {
            update new Payout__c(Id = payout.Id, Notification_Sent__c = true);
        }
        return results;
    }
}