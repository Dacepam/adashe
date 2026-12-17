@IsTest
private class WalletControllerTest {

    private static User makeUser(String suffix) {
        Profile p = [SELECT Id FROM Profile WHERE UserType = 'Standard' LIMIT 1];
        String uniqueValue = String.valueOf(DateTime.now().getTime()) + suffix;
        User u = new User(
            Alias = ('w' + suffix).left(8),
            Email = 'wallet-' + uniqueValue + '@adashe.test',
            EmailEncodingKey = 'UTF-8', LastName = 'Wallet ' + suffix,
            LanguageLocaleKey = 'en_US', LocaleSidKey = 'en_US',
            TimeZoneSidKey = 'Africa/Lagos', ProfileId = p.Id,
            Username = 'wallet-' + uniqueValue + '@adashe.test'
        );
        insert u;
        return u;
    }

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
    static void memberWalletMethodsDoNotReturnAnotherMembersLedger() {
        Member__c otherMember = new Member__c(Name = 'Other wallet owner');
        insert otherMember;
        Wallet__c otherWallet = [
            SELECT Id FROM Wallet__c WHERE Member__c = :otherMember.Id LIMIT 1
        ];
        WalletLedgerService.postEntry(otherWallet.Id, 'Credit', 'Top-up', 700,
            'WALLET-ISOLATION-OTHER-001', 'Other member entry');

        Wallet__c ownWallet = WalletController.getMyWallet();
        WalletLedgerService.postEntry(ownWallet.Id, 'Credit', 'Top-up', 125,
            'WALLET-ISOLATION-OWN-001', 'Own member entry');
        List<Ledger_Entry__c> entries = WalletController.getMyEntries();
        System.assertNotEquals(otherWallet.Id, ownWallet.Id);
        System.assertEquals(0, [
            SELECT COUNT() FROM Ledger_Entry__c
            WHERE Wallet__c = :ownWallet.Id
              AND Reference__c = 'WALLET-ISOLATION-OTHER-001'
        ]);
        System.assertEquals(1, entries.size(), 'The member should receive their own ledger entry.');
        for (Ledger_Entry__c entry : entries) {
            System.assertNotEquals('WALLET-ISOLATION-OTHER-001', entry.Reference__c);
        }
    }

    @IsTest
    static void platformAdminCanReadWalletsAndWalletEntries() {
        Wallet__c wallet = [
            SELECT Id
            FROM Wallet__c
            WHERE Member__r.User__c = :UserInfo.getUserId()
            LIMIT 1
        ];

        User platformAdmin = makeUser('platformadmin');
        PermissionSet adminPermission = [
            SELECT Id FROM PermissionSet WHERE Name = 'Adashe_Platform_Admin' LIMIT 1
        ];
        // Isolate setup-object DML from subsequent business-record DML.
        System.runAs(new User(Id = UserInfo.getUserId())) {
            insert new PermissionSetAssignment(
                AssigneeId = platformAdmin.Id,
                PermissionSetId = adminPermission.Id
            );
        }

        WalletLedgerService.postEntry(
            wallet.Id,
            'Credit',
            'Top-up',
            300,
            'WALLET-CONTROLLER-COVERAGE-002',
            'Admin wallet controller test credit'
        );

        Test.startTest();
        List<Wallet__c> wallets;
        List<Ledger_Entry__c> entries;
        List<Ledger_Entry__c> nullWalletEntries;
        System.runAs(platformAdmin) {
            wallets = WalletController.getAdminWallets();
            entries = WalletController.getEntriesForWallet(wallet.Id);
            nullWalletEntries = WalletController.getEntriesForWallet(null);
        }
        Test.stopTest();

        System.assertEquals(1, wallets.size());
        System.assertEquals(wallet.Id, wallets[0].Id);
        System.assertEquals(1, entries.size());
        System.assertEquals(0, nullWalletEntries.size());
    }

    @IsTest
    static void userWithoutPlatformPermissionCannotCallAdminWalletMethods() {
        User ordinaryUser = makeUser('ordinary');
        Integer denials = 0;
        System.runAs(ordinaryUser) {
            try { WalletController.getAdminWallets(); }
            catch (AuraHandledException expected) { denials++; }
            try { WalletController.getEntriesForWallet(null); }
            catch (AuraHandledException expected) { denials++; }
        }
        System.assertEquals(2, denials, 'Both administrative methods must require the custom permission.');
    }

    @IsTest
    static void chairmanCannotReadMemberWalletOrLedger() {
        User chairman = makeUser('chairman');
        PermissionSet walletAccess = [SELECT Id FROM PermissionSet WHERE Name = 'Adashe_Wallet_User' LIMIT 1];
        PermissionSet dashboardAccess = [SELECT Id FROM PermissionSet WHERE Name = 'Adashe_Portal_Dashboard' LIMIT 1];
        // Isolate permission assignments from business-record creation.
        System.runAs(new User(Id = UserInfo.getUserId())) {
            insert new List<PermissionSetAssignment>{
                new PermissionSetAssignment(AssigneeId = chairman.Id, PermissionSetId = walletAccess.Id),
                new PermissionSetAssignment(AssigneeId = chairman.Id, PermissionSetId = dashboardAccess.Id)
            };
        }

        Member__c privateMember = new Member__c(Name = 'Private Wallet Owner');
        insert privateMember;

        Wallet__c wallet = [
            SELECT Id FROM Wallet__c WHERE Member__c = :privateMember.Id LIMIT 1
        ];

        WalletLedgerService.postEntry(
            wallet.Id, 'Credit', 'Top-up', 50,
            'CHAIRMAN-DENIAL-001', 'Chairman denial test'
        );

        System.runAs(chairman) {
            System.assertEquals(null, WalletController.getMyWallet());
            System.assertEquals(0, WalletController.getMyEntries().size());
            Integer denials = 0;
            try { WalletController.getAdminWallets(); }
            catch (AuraHandledException expected) { denials++; }
            try { WalletController.getEntriesForWallet(wallet.Id); }
            catch (AuraHandledException expected) { denials++; }
            System.assertEquals(2, denials);
        }
    }

}
