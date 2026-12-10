@IsTest
private class CycleNotificationServiceTest {
    private static Id payoutId() {
        return [SELECT Id FROM Payout__c WHERE Payout_Key__c = 'SPRINT5-NOTIFY-KEY' LIMIT 1].Id;
    }

    @TestSetup
    static void setupData() {
        Savings_Group__c groupRecord = new Savings_Group__c(
            Name = 'Sprint 5 Notification Group',
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 1000,
            Frequency__c = 'Monthly',
            Admin__c = UserInfo.getUserId()
        );
        insert groupRecord;

        Savings_Cycle__c cycle = new Savings_Cycle__c(
            Name = 'Sprint 5 Notification Cycle',
            Savings_Group__c = groupRecord.Id,
            Start_Date__c = Date.today().addMonths(-2),
            End_Date__c = Date.today().addDays(-1),
            Status__c = 'Closed'
        );
        insert cycle;

        Member__c member = new Member__c(
            Name = 'Notification Test Member',
            Email__c = 'notification-test@example.com'
        );
        insert member;
        Membership__c membership = new Membership__c(
            Member__c = member.Id,
            Savings_Group__c = groupRecord.Id,
            Status__c = 'Active',
            Join_Date__c = Date.today().addMonths(-2)
        );
        insert membership;

        insert new Payout__c(
            Savings_Cycle__c = cycle.Id,
            Membership__c = membership.Id,
            Principal__c = 1000,
            Interest__c = 0,
            Total__c = 1000,
            Status__c = 'Paid',
            Paid_Date__c = Date.today(),
            Payout_Key__c = 'SPRINT5-NOTIFY-KEY'
        );
    }

    @IsTest
    static void sendsEmailAndMarksNotificationSent() {
        Test.startTest();
        Messaging.SendEmailResult[] results =
            CycleNotificationService.notifyPayoutPaid(payoutId());
        Test.stopTest();

        Payout__c payout = [
            SELECT Notification_Sent__c, Notification_Error__c
            FROM Payout__c WHERE Id = :payoutId()
        ];
        System.assertEquals(1, results.size());
        System.assertEquals(true, results[0].isSuccess());
        System.assertEquals(true, payout.Notification_Sent__c);
        System.assertEquals(null, payout.Notification_Error__c);
    }

    @IsTest
    static void duplicateNotificationIsSuppressed() {
        CycleNotificationService.notifyPayoutPaid(payoutId());
        Integer emailInvocations = Limits.getEmailInvocations();
        Messaging.SendEmailResult[] duplicate =
            CycleNotificationService.notifyPayoutPaid(payoutId());
        System.assertEquals(0, duplicate.size());
        System.assertEquals(emailInvocations, Limits.getEmailInvocations());
    }

    @IsTest
    static void missingEmailIsRecordedWithoutSending() {
        Member__c member = [
            SELECT Id FROM Member__c WHERE Name = 'Notification Test Member' LIMIT 1
        ];
        update new Member__c(Id = member.Id, Email__c = null);

        Messaging.SendEmailResult[] results =
            CycleNotificationService.notifyPayoutPaid(payoutId());
        Payout__c payout = [
            SELECT Notification_Sent__c, Notification_Error__c
            FROM Payout__c WHERE Id = :payoutId()
        ];
        System.assertEquals(0, results.size());
        System.assertEquals(false, payout.Notification_Sent__c);
        System.assertEquals('Member email address is missing.', payout.Notification_Error__c);
    }

    @IsTest
    static void rejectsUnpaidPayout() {
        Payout__c payout = [
            SELECT Id FROM Payout__c WHERE Payout_Key__c = 'SPRINT5-NOTIFY-KEY' LIMIT 1
        ];
        update new Payout__c(Id = payout.Id, Status__c = 'Pending');
        Boolean rejected = false;
        try {
            CycleNotificationService.notifyPayoutPaid(payout.Id);
        } catch (AuraHandledException e) {
            rejected = true;
        }
        System.assert(rejected, 'An unpaid payout must not trigger a completion email.');
    }

    @IsTest
    static void rejectsNullPayoutId() {
        Boolean rejected = false;
        try {
            CycleNotificationService.notifyPayoutPaid(null);
        } catch (AuraHandledException e) {
            rejected = true;
        }
        System.assert(rejected);
    }
}
