@IsTest
private class PayoutNotificationJobTest {
    @TestSetup
    static void setupData() {
        Savings_Group__c groupRecord = new Savings_Group__c(
            Name = 'Sprint 5 Queueable Notification Group',
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 1000,
            Frequency__c = 'Monthly',
            Admin__c = UserInfo.getUserId()
        );
        insert groupRecord;

        Savings_Cycle__c cycle = new Savings_Cycle__c(
            Name = 'Sprint 5 Queueable Notification Cycle',
            Savings_Group__c = groupRecord.Id,
            Start_Date__c = Date.today().addMonths(-2),
            End_Date__c = Date.today().addDays(-1),
            Status__c = 'Closed'
        );
        insert cycle;

        Member__c member = new Member__c(
            Name = 'Queueable Notification Member',
            Email__c = 'queueable-test@example.com'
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
            Principal__c = 500,
            Interest__c = 0,
            Total__c = 500,
            Status__c = 'Paid',
            Paid_Date__c = Date.today(),
            Payout_Key__c = 'SPRINT5-QUEUEABLE-KEY'
        );
    }

    @IsTest
    static void queueableDeliversPaidPayoutNotification() {
        Id payoutId = [
            SELECT Id FROM Payout__c
            WHERE Payout_Key__c = 'SPRINT5-QUEUEABLE-KEY' LIMIT 1
        ].Id;
        Test.startTest();
        System.enqueueJob(new PayoutNotificationJob(payoutId));
        Test.stopTest();

        System.assertEquals(true, [
            SELECT Notification_Sent__c FROM Payout__c WHERE Id = :payoutId
        ].Notification_Sent__c);
    }

    @IsTest
    static void queueableContainsNotificationExceptions() {
        Payout__c payout = [
            SELECT Id FROM Payout__c
            WHERE Payout_Key__c = 'SPRINT5-QUEUEABLE-KEY' LIMIT 1
        ];
        delete payout;
        Test.startTest();
        System.enqueueJob(new PayoutNotificationJob(payout.Id));
        Test.stopTest();
        System.assertEquals(0, [SELECT COUNT() FROM Payout__c]);
    }
}
