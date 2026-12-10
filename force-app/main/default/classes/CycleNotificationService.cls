public without sharing class CycleNotificationService {
    public static Messaging.SendEmailResult[] notifyPayoutPaid(Id payoutId) {
        if (payoutId == null) throw new AuraHandledException('A payout ID is required.');
        Payout__c payout = [
            SELECT Id, Status__c, Total__c, Paid_Date__c, Payout_Key__c, Notification_Sent__c, Notification_Error__c,
                   Membership__r.Member__r.Name, Membership__r.Member__r.Email__c,
                   Savings_Cycle__r.Name
            FROM Payout__c WHERE Id = :payoutId LIMIT 1 FOR UPDATE
        ];
        if (payout.Status__c != 'Paid') throw new AuraHandledException('Only a paid payout can trigger a payout notification.');
        if (payout.Notification_Sent__c) return new Messaging.SendEmailResult[0];
        String recipient = payout.Membership__r.Member__r.Email__c;
        if (String.isBlank(recipient)) {
            update new Payout__c(Id = payout.Id, Notification_Error__c = 'Member email address is missing.');
            return new Messaging.SendEmailResult[0];
        }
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
            update new Payout__c(Id = payout.Id, Notification_Sent__c = true, Notification_Error__c = null);
        } else {
            String errorText = 'Email delivery did not return a successful result.';
            if (!results.isEmpty()) {
                Messaging.SendEmailError[] errors = results[0].getErrors();
                if (errors != null && !errors.isEmpty()) errorText = errors[0].getMessage();
            }
            update new Payout__c(Id = payout.Id, Notification_Error__c = errorText);
        }
        return results;
    }
}