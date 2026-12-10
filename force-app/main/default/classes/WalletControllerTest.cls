@IsTest
private class WalletControllerTest {

    @TestSetup
    static void setupData() {
        Member__c memberRecord = new Member__c(
            Name = 'Wallet Controller Member',
            Email__c = 'wallet.member@example.test',
            User__c = UserInfo.getUserId()
        );
        insert memberRecord;
    }

    @IsTest
    static void memberCanReadWalletEntriesAndBalance() {
        Wallet__c wallet = [
            SELECT Id, Member__c
            FROM Wallet__c
            WHERE Member__r.User__c = :UserInfo.getUserId()
            LIMIT 1
        ];

        WalletLedgerService.postEntry(
            wallet.Id,
            'Credit',
            'Top-up',
            1250,
            'WALLET-CONTROLLER-COVERAGE-001',
            'Wallet controller test credit'
        );

        Test.startTest();
        Wallet__c resultWallet = WalletController.getMyWallet();
        List<Ledger_Entry__c> entries = WalletController.getMyEntries();
        Decimal balance = WalletController.getCurrentBalance();
        Test.stopTest();

        System.assertEquals(wallet.Id, resultWallet.Id);
        System.assertEquals(wallet.Member__c, resultWallet.Member__c);
        System.assertEquals(1, entries.size());
        System.assertEquals('Credit', entries[0].Entry_Type__c);
        System.assertEquals('Top-up', entries[0].Category__c);
        System.assertEquals(1250, balance);
    }

    @IsTest
    static void platformAdminCanReadWalletsAndWalletEntries() {
        Wallet__c wallet = [
            SELECT Id
            FROM Wallet__c
            WHERE Member__r.User__c = :UserInfo.getUserId()
            LIMIT 1
        ];

        WalletLedgerService.postEntry(
            wallet.Id,
            'Credit',
            'Top-up',
            300,
            'WALLET-CONTROLLER-COVERAGE-002',
            'Admin wallet controller test credit'
        );

        Test.startTest();
        List<Wallet__c> wallets = WalletController.getAdminWallets();
        List<Ledger_Entry__c> entries =
            WalletController.getEntriesForWallet(wallet.Id);
        List<Ledger_Entry__c> nullWalletEntries =
            WalletController.getEntriesForWallet(null);
        Test.stopTest();

        System.assertEquals(1, wallets.size());
        System.assertEquals(wallet.Id, wallets[0].Id);
        System.assertEquals(1, entries.size());
        System.assertEquals(0, nullWalletEntries.size());
    }

}
