@IsTest
private class PayoutSettlementServiceTest {
    private static Id cycleId() {
        return [SELECT Id FROM Savings_Cycle__c WHERE Name = 'Sprint 5 Settlement Cycle' LIMIT 1].Id;
    }

    @TestSetup
    static void setupData() {
        Savings_Group__c groupRecord = new Savings_Group__c(
            Name = 'Sprint 5 Settlement Group',
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 1000,
            Frequency__c = 'Monthly',
            Admin__c = UserInfo.getUserId()
        );
        insert groupRecord;

        Savings_Cycle__c cycle = new Savings_Cycle__c(
            Name = 'Sprint 5 Settlement Cycle',
            Savings_Group__c = groupRecord.Id,
            Start_Date__c = Date.today().addMonths(-2),
            End_Date__c = Date.today().addDays(-1),
            Status__c = 'Active'
        );
        insert cycle;

        Member__c member = new Member__c(Name = 'Settlement Member');
        insert member;
        Membership__c membership = new Membership__c(
            Member__c = member.Id, Savings_Group__c = groupRecord.Id,
            Status__c = 'Active', Join_Date__c = Date.today().addMonths(-2)
        );
        insert membership;

        insert new Contribution__c(
            Savings_Cycle__c = cycle.Id, Membership__c = membership.Id,
            Due_Date__c = Date.today().addDays(-5), Amount_Due__c = 2500,
            Amount_Paid__c = 2500, Paid_Date__c = Date.today().addDays(-3),
            Status__c = 'Paid'
        );
    }

    @IsTest
    static void settlementCreditsWalletAndClosesCycleAsPaidOut() {
        List<Payout__c> generated = CycleCloseoutService.closeCycle(cycleId());
        Payout__c payout = generated[0];

        Test.startTest();
        Payout__c settled = PayoutSettlementService.settle(payout.Id);
        Test.stopTest();

        settled = [SELECT Status__c, Paid_Date__c, Ledger_Entry__c, Total__c
                   FROM Payout__c WHERE Id = :payout.Id];
        System.assertEquals('Paid', settled.Status__c);
        System.assertEquals(Date.today(), settled.Paid_Date__c);
        System.assertNotEquals(null, settled.Ledger_Entry__c);

        Ledger_Entry__c entry = [SELECT Amount__c, Entry_Type__c, Category__c, Reference__c
                                 FROM Ledger_Entry__c WHERE Id = :settled.Ledger_Entry__c];
        System.assertEquals(settled.Total__c, entry.Amount__c);
        System.assertEquals('Credit', entry.Entry_Type__c);
        System.assertEquals('Payout', entry.Category__c);
        System.assert(entry.Reference__c.startsWith('PAYOUT:'));

        System.assertEquals('Paid Out',
            [SELECT Status__c FROM Savings_Cycle__c WHERE Id = :cycleId()].Status__c);
        Payout__c notificationState = [
            SELECT Notification_Sent__c, Notification_Error__c
            FROM Payout__c WHERE Id = :payout.Id
        ];
        System.assertEquals(false, notificationState.Notification_Sent__c);
        System.assertEquals('Member email address is missing.', notificationState.Notification_Error__c);
    }

    @IsTest
    static void repeatedSettlementDoesNotDuplicateLedgerEntry() {
        List<Payout__c> generated = CycleCloseoutService.closeCycle(cycleId());
        Payout__c payout = generated[0];
        PayoutSettlementService.settle(payout.Id);
        Integer beforeCount = [SELECT COUNT() FROM Ledger_Entry__c];
        Test.startTest();
        PayoutSettlementService.settle(payout.Id);
        Test.stopTest();
        System.assertEquals(beforeCount, [SELECT COUNT() FROM Ledger_Entry__c]);
    }
}