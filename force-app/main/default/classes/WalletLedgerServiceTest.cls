@IsTest
private class WalletLedgerServiceTest {

    @TestSetup
    static void setupData() {
        Savings_Group__c grp = new Savings_Group__c(
            Name = 'Wallet Test Group',
            Group_Type__c = 'Savings With Interest',
            Status__c = 'Active',
            Contribution_Amount__c = 5000,
            Frequency__c = 'Monthly',
            Admin__c = UserInfo.getUserId()
        );
        insert grp;

        Savings_Cycle__c cycle = new Savings_Cycle__c(
            Name = 'Wallet Test Cycle',
            Savings_Group__c = grp.Id,
            Start_Date__c = Date.today().addDays(-30),
            End_Date__c = Date.today().addMonths(2),
            Interest_Rate__c = 10,
            Interest_Type__c = 'Simple',
            Interest_Period_End__c = Date.today().addDays(10)
        );
        insert cycle;

        Member__c memberRecord = new Member__c(
            Name = 'Wallet Test Member',
            User__c = UserInfo.getUserId()
        );
        insert memberRecord;

        Membership__c membership = new Membership__c(
            Member__c = memberRecord.Id,
            Savings_Group__c = grp.Id,
            Status__c = 'Active',
            Join_Date__c = Date.today().addDays(-30)
        );
        insert membership;

        insert new Contribution__c(
            Savings_Cycle__c = cycle.Id,
            Membership__c = membership.Id,
            Due_Date__c = Date.today(),
            Amount_Due__c = 5000,
            Amount_Paid__c = 0,
            Status__c = 'Pending',
            Interest_Eligible__c = false
        );
    }

    private static Wallet__c getTestWallet() {
        return [
            SELECT Id, Member__c, Balance__c, Status__c
            FROM Wallet__c
            LIMIT 1
        ];
    }

    @IsTest
    static void createsWalletAutomatically() {
        Wallet__c wallet = getTestWallet();

        System.assertNotEquals(null, wallet.Id);
        System.assertEquals('Active', wallet.Status__c);
        System.assertEquals(0, wallet.Balance__c);
    }

    @IsTest
    static void creditsDebitsAndPreventsDuplicatePosting() {
        Wallet__c wallet = getTestWallet();

        Test.startTest();

        Ledger_Entry__c creditEntry = WalletLedgerService.credit(
            wallet.Id, 10000, 'Top-up',
            'TEST-CREDIT-001', 'Test wallet funding'
        );

        Ledger_Entry__c duplicateCredit =
            WalletLedgerService.credit(
                wallet.Id, 10000, 'Top-up',
                'TEST-CREDIT-001', 'Repeated request'
            );

        Ledger_Entry__c debitEntry = WalletLedgerService.debit(
            wallet.Id, 3000, 'Fee',
            'TEST-DEBIT-001', 'Test debit'
        );

        Test.stopTest();

        System.assertEquals(creditEntry.Id, duplicateCredit.Id);
        System.assertEquals('Credit', creditEntry.Entry_Type__c);
        System.assertEquals(7000, debitEntry.Balance_After__c);
        System.assertEquals(7000,
            WalletLedgerService.calculateBalance(wallet.Id));

        wallet = [
            SELECT Balance__c
            FROM Wallet__c
            WHERE Id = :wallet.Id
        ];

        System.assertEquals(7000, wallet.Balance__c);
    }

    @IsTest
    static void rejectsOverdraftAndAllowsZeroBalance() {
        Wallet__c wallet = getTestWallet();

        WalletLedgerService.credit(
            wallet.Id, 5000, 'Top-up',
            'TEST-EXACT-CREDIT', 'Funding'
        );

        Boolean overdraftRejected = false;

        try {
            WalletLedgerService.debit(
                wallet.Id, 5001, 'Fee',
                'TEST-OVERDRAFT', 'Should fail'
            );
        } catch (Exception ex) {
            overdraftRejected = true;
        }

        System.assert(
            overdraftRejected,
            'A debit greater than the balance must be rejected.'
        );

        System.assertEquals(
            5000,
            WalletLedgerService.calculateBalance(wallet.Id)
        );

        Ledger_Entry__c finalDebit = WalletLedgerService.debit(
            wallet.Id, 5000, 'Fee',
            'TEST-EXACT-DEBIT', 'Exact balance debit'
        );

        System.assertEquals(0, finalDebit.Balance_After__c);
        System.assertEquals(
            0,
            WalletLedgerService.calculateBalance(wallet.Id)
        );
    }

    @IsTest
    static void reversesOriginalEntryWithoutChangingHistory() {
        Wallet__c wallet = getTestWallet();

        Ledger_Entry__c original = WalletLedgerService.credit(
            wallet.Id, 2500, 'Top-up',
            'TEST-REVERSAL-ORIGINAL', 'Original credit'
        );

        Test.startTest();

        Ledger_Entry__c reversal =
            LedgerReversalService.reverseEntry(
                original.Id, 'Test correction'
            );

        Ledger_Entry__c repeatedReversal =
            LedgerReversalService.reverseEntry(
                original.Id, 'Repeated reversal request'
            );

        Test.stopTest();

        System.assertEquals(reversal.Id, repeatedReversal.Id);
        System.assertEquals('Debit', reversal.Entry_Type__c);
        System.assertEquals('Reversal', reversal.Category__c);
        System.assertEquals(original.Id, reversal.Reversal_Of__c,
            'The reversal must retain a lookup to the immutable original entry.');
        System.assertEquals(
            'REV-' + String.valueOf(original.Id),
            reversal.Reference__c,
            'The reversal must carry the deterministic reference of its original entry.'
        );
        System.assertEquals(
            0,
            WalletLedgerService.calculateBalance(wallet.Id)
        );

        System.assertEquals(
            2,
            [SELECT COUNT() FROM Ledger_Entry__c
             WHERE Wallet__c = :wallet.Id]
        );
    }

    @IsTest
    static void preventsLedgerUpdateAndDelete() {
        Wallet__c wallet = getTestWallet();

        Ledger_Entry__c entry = WalletLedgerService.credit(
            wallet.Id, 1000, 'Top-up',
            'TEST-IMMUTABLE', 'Immutable entry'
        );

        entry.Narration__c = 'Attempted modification';

        Database.SaveResult updateResult =
            Database.update(entry, false, AccessLevel.SYSTEM_MODE);

        System.assertEquals(
            false,
            updateResult.isSuccess(),
            'Ledger update must be rejected.'
        );
        System.assert(
            !updateResult.getErrors().isEmpty(),
            'Update rejection must include a trigger error.'
        );
        System.assert(
            updateResult.getErrors()[0].getMessage().contains(
                'Ledger entries are immutable. Post a reversal instead.'
            ),
            'Unexpected update error: ' +
            updateResult.getErrors()[0].getMessage()
        );

        Database.DeleteResult deleteResult =
            Database.delete(entry, false, AccessLevel.SYSTEM_MODE);

        System.assertEquals(
            false,
            deleteResult.isSuccess(),
            'Ledger delete must be rejected.'
        );
        System.assert(
            !deleteResult.getErrors().isEmpty(),
            'Delete rejection must include a trigger error.'
        );
        System.assert(
            deleteResult.getErrors()[0].getMessage().contains(
                'Ledger entries cannot be deleted. Post a reversal instead.'
            ),
            'Unexpected delete error: ' +
            deleteResult.getErrors()[0].getMessage()
        );

        System.assertEquals(
            1,
            [SELECT COUNT() FROM Ledger_Entry__c
             WHERE Id = :entry.Id]
        );
    }

    @IsTest
    static void paysContributionFromWallet() {
        Wallet__c wallet = getTestWallet();

        WalletLedgerService.credit(
            wallet.Id, 5000, 'Top-up',
            'TEST-CONTRIBUTION-FUNDING', 'Wallet funding'
        );

        Contribution__c contribution = [
            SELECT Id
            FROM Contribution__c
            LIMIT 1
        ];

        Test.startTest();

        Ledger_Entry__c payment =
            WalletContributionPaymentService.payContribution(
                contribution.Id, Date.today()
            );

        Test.stopTest();

        Ledger_Entry__c persistedPayment = [
            SELECT Id, Contribution__c, Wallet__c, Entry_Type__c,
                   Category__c, Reference__c
            FROM Ledger_Entry__c
            WHERE Id = :payment.Id
            WITH SYSTEM_MODE
        ];

        System.assertEquals(
            contribution.Id,
            persistedPayment.Contribution__c,
            'DIAGNOSTIC: The persisted ledger entry must retain its contribution relationship.'
        );


        contribution = [
            SELECT Status__c, Amount_Paid__c, Paid_Date__c,
                   Interest_Eligible__c
            FROM Contribution__c
            WHERE Id = :contribution.Id
        ];

        System.assertEquals('Paid', contribution.Status__c);
        System.assertEquals(5000, contribution.Amount_Paid__c);
        System.assertEquals(Date.today(), contribution.Paid_Date__c);
        System.assertEquals(true, contribution.Interest_Eligible__c);

        System.assertEquals('Debit', payment.Entry_Type__c);
        System.assertEquals('Contribution', payment.Category__c);
        System.assertEquals(contribution.Id, payment.Contribution__c,
            'The immutable wallet payment must retain its contribution relationship.');
        System.assertEquals(
            0,
            WalletLedgerService.calculateBalance(wallet.Id)
        );
    }

    @IsTest
    static void rejectsContributionPaymentWithInsufficientFunds() {
        Wallet__c wallet = getTestWallet();

        Contribution__c contribution = [
            SELECT Id
            FROM Contribution__c
            LIMIT 1
        ];

        Boolean rejected = false;

        try {
            WalletContributionPaymentService.payContribution(
                contribution.Id, Date.today()
            );
        } catch (Exception ex) {
            rejected = true;
        }

        System.assert(rejected);

        contribution = [
            SELECT Status__c, Amount_Paid__c
            FROM Contribution__c
            WHERE Id = :contribution.Id
        ];

        System.assertEquals('Pending', contribution.Status__c);
        System.assertEquals(0, contribution.Amount_Paid__c);

        System.assertEquals(
            0,
            [SELECT COUNT() FROM Ledger_Entry__c
             WHERE Wallet__c = :wallet.Id]
        );
    }
    @IsTest
    static void rollsBackWalletDebitWhenContributionUpdateFails() {
        Wallet__c wallet = getTestWallet();

        WalletLedgerService.credit(
            wallet.Id, 5000, 'Top-up',
            'TEST-ATOMIC-CONTRIBUTION-FUNDING', 'Wallet funding'
        );

        Contribution__c contribution = [
            SELECT Id, Status__c, Amount_Paid__c
            FROM Contribution__c
            LIMIT 1
        ];

        WalletContributionPaymentService.failContributionUpdateForTest = true;
        Boolean failedAsExpected = false;

        try {
            WalletContributionPaymentService.payContribution(
                contribution.Id, Date.today()
            );
        } catch (AuraHandledException expected) {
            failedAsExpected = true;
        } finally {
            WalletContributionPaymentService.failContributionUpdateForTest = false;
        }

        System.assertEquals(
            true,
            failedAsExpected,
            'The simulated post-debit failure should be surfaced.'
        );

        System.assertEquals(
            5000,
            WalletLedgerService.calculateBalance(wallet.Id),
            'The wallet balance must be restored when contribution processing fails.'
        );

        System.assertEquals(
            1,
            [SELECT COUNT() FROM Ledger_Entry__c WHERE Wallet__c = :wallet.Id],
            'Only the original funding entry should remain; the debit must be rolled back.'
        );

        contribution = [
            SELECT Status__c, Amount_Paid__c, Paid_Date__c
            FROM Contribution__c
            WHERE Id = :contribution.Id
        ];

        System.assertEquals('Pending', contribution.Status__c);
        System.assertEquals(0, contribution.Amount_Paid__c);
        System.assertEquals(null, contribution.Paid_Date__c);
    }

    @IsTest
    static void testsWalletServiceEdgeCases() {
        Wallet__c wallet = getTestWallet();

        WalletService.createWallets(null);
        WalletService.createWallets(new List<Member__c>());
        WalletService.createWallets(
            new List<Member__c>{ new Member__c() }
        );

        System.assertEquals(
            null,
            WalletService.getWalletForMember(null)
        );

        Wallet__c existing = WalletService.getOrCreateWallet(
            wallet.Member__c
        );

        System.assertEquals(wallet.Id, existing.Id);

        Boolean rejected = false;
        try {
            WalletService.getOrCreateWallet(null);
        } catch (Exception ex) {
            rejected = true;
        }

        System.assert(rejected);
    }

    @IsTest
    static void createsWalletWhenOneDoesNotExist() {
        Wallet__c wallet = getTestWallet();
        Id memberId = wallet.Member__c;

        delete wallet;

        Wallet__c created = WalletService.getOrCreateWallet(memberId);

        System.assertNotEquals(null, created.Id);
        System.assertEquals(memberId, created.Member__c);
        System.assertEquals('Active', created.Status__c);
        System.assertEquals(0, created.Balance__c);
    }

    @IsTest
    static void rejectsInvalidLedgerInputs() {
        Wallet__c wallet = getTestWallet();
        Integer rejectedCount = 0;

        try {
            WalletLedgerService.calculateBalance(null);
        } catch (Exception ex) {
            rejectedCount++;
        }

        try {
            WalletLedgerService.postEntry(
                wallet.Id, 'Transfer', 'Top-up', 100,
                'INVALID-TYPE', 'Invalid type'
            );
        } catch (Exception ex) {
            rejectedCount++;
        }

        try {
            WalletLedgerService.credit(
                wallet.Id, null, 'Top-up',
                'NULL-AMOUNT', 'Null amount'
            );
        } catch (Exception ex) {
            rejectedCount++;
        }

        try {
            WalletLedgerService.credit(
                wallet.Id, 0, 'Top-up',
                'ZERO-AMOUNT', 'Zero amount'
            );
        } catch (Exception ex) {
            rejectedCount++;
        }

        try {
            WalletLedgerService.credit(
                wallet.Id, 100, null,
                'NULL-CATEGORY', 'Missing category'
            );
        } catch (Exception ex) {
            rejectedCount++;
        }

        try {
            WalletLedgerService.credit(
                wallet.Id, 100, 'Top-up',
                null, 'Missing reference'
            );
        } catch (Exception ex) {
            rejectedCount++;
        }

        String longReference = '';
        for (Integer i = 0; i < 81; i++) {
            longReference += 'X';
        }

        try {
            WalletLedgerService.credit(
                wallet.Id, 100, 'Top-up',
                longReference, 'Long reference'
            );
        } catch (Exception ex) {
            rejectedCount++;
        }

        System.assertEquals(7, rejectedCount);
    }

    @IsTest
    static void rejectsConflictingDuplicateReference() {
        Wallet__c wallet = getTestWallet();

        WalletLedgerService.credit(
            wallet.Id, 1000, 'Top-up',
            'DUPLICATE-CONFLICT', 'Original credit'
        );

        Boolean rejected = false;

        try {
            WalletLedgerService.debit(
                wallet.Id, 1000, 'Fee',
                'DUPLICATE-CONFLICT', 'Conflicting debit'
            );
        } catch (Exception ex) {
            rejected = true;
        }

        System.assert(rejected);
    }

    @IsTest
    static void rejectsPostingToFrozenWallet() {
        Wallet__c wallet = getTestWallet();
        wallet.Status__c = 'Frozen';
        Database.update(wallet, AccessLevel.SYSTEM_MODE);

        Boolean rejected = false;

        try {
            WalletLedgerService.credit(
                wallet.Id, 1000, 'Top-up',
                'FROZEN-WALLET-POSTING', 'Attempt on frozen wallet'
            );
        } catch (Exception ex) {
            rejected = true;
        }

        System.assert(rejected);
    }

    @IsTest
    static void validatesContributionPaymentArguments() {
        Integer rejectedCount = 0;

        try {
            WalletContributionPaymentService.payContribution(
                null, Date.today()
            );
        } catch (Exception ex) {
            rejectedCount++;
        }

        Contribution__c contribution = [
            SELECT Id FROM Contribution__c LIMIT 1
        ];

        try {
            WalletContributionPaymentService.payContribution(
                contribution.Id, null
            );
        } catch (Exception ex) {
            rejectedCount++;
        }

        try {
            WalletContributionPaymentService.payContribution(
                contribution.Id, Date.today().addDays(1)
            );
        } catch (Exception ex) {
            rejectedCount++;
        }

        System.assertEquals(3, rejectedCount);
    }

    @IsTest
    static void rejectsAlreadyPaidContribution() {
        Contribution__c contribution = [
            SELECT Id, Status__c
            FROM Contribution__c
            LIMIT 1
        ];

        contribution.Status__c = 'Paid';
        update contribution;

        Boolean rejected = false;

        try {
            WalletContributionPaymentService.payContribution(
                contribution.Id, Date.today()
            );
        } catch (Exception ex) {
            rejected = true;
        }

        System.assert(rejected);
    }

}
