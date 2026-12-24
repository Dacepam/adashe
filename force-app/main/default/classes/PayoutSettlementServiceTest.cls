@IsTest
private class PayoutSettlementServiceTest {
    private static Id cycleId() {
        return [SELECT Id FROM Savings_Cycle__c WHERE Name = 'Sprint 5 Settlement Cycle' LIMIT 1].Id;
    }

    private static User makeChairman() {
        Profile p = [SELECT Id FROM Profile WHERE UserType = 'Standard' LIMIT 1];
        String uniquePart = String.valueOf(DateTime.now().getTime()) + 'settlement';
        User chairman = new User(
            Alias = 'chsettl',
            Email = 'phase4d-settlement-' + uniquePart + '@adashe.test',
            EmailEncodingKey = 'UTF-8',
            LastName = 'Phase4D Settlement Chairman',
            LanguageLocaleKey = 'en_US',
            LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Africa/Lagos',
            ProfileId = p.Id,
            Username = 'phase4d-settlement-' + uniquePart + '@adashe.test'
        );
        insert chairman;

        Set<String> names = new Set<String>{
            'Adashe_Chairman_Dashboard', 'Adashe_Portal_Dashboard'
        };
        List<PermissionSetAssignment> grants = new List<PermissionSetAssignment>();
        for (PermissionSet ps : [SELECT Id FROM PermissionSet WHERE Name IN :names]) {
            grants.add(new PermissionSetAssignment(
                AssigneeId = chairman.Id, PermissionSetId = ps.Id
            ));
        }
        System.assertEquals(2, grants.size(), 'Both required permission sets must exist.');
        insert grants;
        return chairman;
    }

    private static User chairmanUser() {
        return [
            SELECT Id FROM User
            WHERE LastName = 'Phase4D Settlement Chairman'
            LIMIT 1
        ];
    }

    @TestSetup
    static void setupData() {
        User chairman = makeChairman();
        System.runAs(chairman) {
        Savings_Group__c groupRecord = new Savings_Group__c(
            Name = 'Sprint 5 Settlement Group',
            Group_Type__c = 'Fixed Savings',
            Status__c = 'Active',
            Contribution_Amount__c = 1000,
            Frequency__c = 'Monthly',
            Admin__c = chairman.Id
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
    }

    @IsTest
    static void settlementCreditsWalletAndClosesCycleAsPaidOut() {
        System.runAs(chairmanUser()) {

        List<Payout__c> generated = CycleCloseoutService.closeCycle(cycleId());
        Payout__c payout = generated[0];

        Test.startTest();
        Payout__c settled = PayoutSettlementService.settle(payout.Id);
        Test.stopTest();

        settled = [SELECT Status__c, Paid_Date__c, Payout_Key__c, Total__c
                   FROM Payout__c WHERE Id = :payout.Id];
        System.assertEquals('Paid', settled.Status__c);
        System.assertEquals(Date.today(), settled.Paid_Date__c);

        String payoutLedgerReference = 'PAYOUT:' + settled.Payout_Key__c;
        Ledger_Entry__c entry = [
            SELECT Amount__c, Entry_Type__c, Category__c, Reference__c
            FROM Ledger_Entry__c
            WHERE Reference__c = :payoutLedgerReference
            LIMIT 1
        ];
        System.assertEquals(settled.Total__c, entry.Amount__c);
        System.assertEquals('Credit', entry.Entry_Type__c);
        System.assertEquals('Payout', entry.Category__c);
        System.assert(entry.Reference__c.startsWith('PAYOUT:'));

        System.assertEquals('Paid Out',
            [SELECT Status__c FROM Savings_Cycle__c WHERE Id = :cycleId()].Status__c);

        }
    }

    @IsTest
    static void repeatedSettlementDoesNotDuplicateLedgerEntry() {
        System.runAs(chairmanUser()) {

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

    @IsTest
    static void rejectsSettlementWhileCycleIsActive() {
        System.runAs(chairmanUser()) {

        Membership__c membership = [
            SELECT Id FROM Membership__c
            WHERE Savings_Group__r.Name = 'Sprint 5 Settlement Group' LIMIT 1
        ];
        Payout__c payout = new Payout__c(
            Savings_Cycle__c = cycleId(),
            Membership__c = membership.Id,
            Principal__c = 1000,
            Interest__c = 0,
            Total__c = 1000,
            Status__c = 'Pending',
            Payout_Key__c = 'SPRINT5-ACTIVE-CYCLE-REJECT'
        );
        insert payout;

        Boolean rejected = false;
        try {
            PayoutSettlementService.settle(payout.Id);
        } catch (AuraHandledException e) {
            rejected = true;
        }
        System.assert(rejected, 'Payout settlement must wait until cycle closeout completes.');
        System.assertEquals('Pending', [
            SELECT Status__c FROM Payout__c WHERE Id = :payout.Id
        ].Status__c);

        }
    }

    @IsTest
    static void rejectsNonPositivePayoutTotal() {
        System.runAs(chairmanUser()) {

        Payout__c payout = CycleCloseoutService.closeCycle(cycleId())[0];
        update new Payout__c(Id = payout.Id, Total__c = 0);

        Boolean rejected = false;
        try {
            PayoutSettlementService.settle(payout.Id);
        } catch (AuraHandledException e) {
            rejected = true;
        }
        System.assert(rejected, 'A zero-value payout must not create a wallet credit.');
        System.assertEquals('Pending', [
            SELECT Status__c FROM Payout__c WHERE Id = :payout.Id
        ].Status__c);

        }
    }

    @IsTest
    static void settleAllReturnsEmptyWhenCycleHasNoPayouts() {
        System.runAs(chairmanUser()) {

        Test.startTest();
        List<Payout__c> settled = PayoutSettlementService.settleAll(cycleId());
        Test.stopTest();
        System.assertEquals(0, settled.size());

        }
    }


    @IsTest
    static void payoutReversalReconcilesPayoutLedgerAndWallet() {
        System.runAs(chairmanUser()) {

        Payout__c payout = CycleCloseoutService.closeCycle(cycleId())[0];
        payout = PayoutSettlementService.settle(payout.Id);

        payout = [
            SELECT Id, Status__c, Total__c, Payout_Key__c,
                   Membership__r.Member__c
            FROM Payout__c WHERE Id = :payout.Id
        ];
        String payoutLedgerReference = 'PAYOUT:' + payout.Payout_Key__c;
        Ledger_Entry__c payoutEntry = [
            SELECT Id
            FROM Ledger_Entry__c
            WHERE Reference__c = :payoutLedgerReference
            LIMIT 1
        ];
        Wallet__c wallet = [
            SELECT Id, Balance__c
            FROM Wallet__c
            WHERE Member__c = :payout.Membership__r.Member__c
            LIMIT 1
        ];

        System.assertEquals('Paid', payout.Status__c);
        System.assertEquals(payout.Total__c, wallet.Balance__c);
        System.assertEquals(
            payout.Total__c,
            WalletLedgerService.calculateBalance(wallet.Id),
            'Wallet snapshot and ledger-derived balance must reconcile after payout.'
        );

        Test.startTest();
        Ledger_Entry__c reversal = LedgerReversalService.reverseEntry(
            payoutEntry.Id, 'Payout correction'
        );
        Test.stopTest();

        Payout__c reversedPayout = [
            SELECT Status__c FROM Payout__c WHERE Id = :payout.Id
        ];
        reversal = [
            SELECT Entry_Type__c, Category__c, Amount__c, Reversal_Of__c
            FROM Ledger_Entry__c WHERE Id = :reversal.Id
        ];
        wallet = [
            SELECT Balance__c FROM Wallet__c WHERE Id = :wallet.Id
        ];

        System.assertEquals('Reversed', reversedPayout.Status__c);
        System.assertEquals('Debit', reversal.Entry_Type__c);
        System.assertEquals('Reversal', reversal.Category__c);
        System.assertEquals(payout.Total__c, reversal.Amount__c);
        System.assertEquals(payoutEntry.Id, reversal.Reversal_Of__c);
        System.assertEquals(0, wallet.Balance__c);
        System.assertEquals(
            0,
            WalletLedgerService.calculateBalance(wallet.Id),
            'Wallet snapshot and ledger-derived balance must reconcile after reversal.'
        );

        }
    }

}
