@IsTest
private class WalletServiceTest {

    private static Member__c createMember(String memberName) {
        Member__c member = new Member__c(Name = memberName);
        insert member;
        return member;
    }

    @IsTest
    static void createWalletsHandlesNullAndEmptyLists() {
        Test.startTest();
        WalletService.createWallets(null);
        WalletService.createWallets(new List<Member__c>());
        Test.stopTest();

        System.assertEquals(0, [SELECT COUNT() FROM Wallet__c]);
    }

    @IsTest
    static void createWalletsIgnoresMembersWithoutIds() {
        Member__c unsavedMember = new Member__c(Name = 'Unsaved Member');

        Test.startTest();
        WalletService.createWallets(new List<Member__c>{unsavedMember});
        Test.stopTest();

        System.assertEquals(0, [SELECT COUNT() FROM Wallet__c]);
    }

    @IsTest
    static void createWalletsCreatesMissingWalletAndIsIdempotent() {
        Member__c member = createMember('Wallet Creation Member');

        // The member trigger may have created the wallet automatically.
        List<Wallet__c> existing = [
            SELECT Id FROM Wallet__c WHERE Member__c = :member.Id
        ];
        if (!existing.isEmpty()) {
            delete existing;
        }

        Test.startTest();
        WalletService.createWallets(new List<Member__c>{member});
        WalletService.createWallets(new List<Member__c>{member});
        Test.stopTest();

        List<Wallet__c> wallets = [
            SELECT Id, Balance__c, Status__c
            FROM Wallet__c
            WHERE Member__c = :member.Id
        ];

        System.assertEquals(1, wallets.size());
        System.assertEquals(0, wallets[0].Balance__c);
        System.assertEquals('Active', wallets[0].Status__c);
    }

    @IsTest
    static void getWalletForMemberHandlesNullAndMissingWallet() {
        System.assertEquals(null, WalletService.getWalletForMember(null));

        Member__c member = createMember('Wallet Lookup Member');

        List<Wallet__c> wallets = [
            SELECT Id FROM Wallet__c WHERE Member__c = :member.Id
        ];
        if (!wallets.isEmpty()) {
            delete wallets;
        }

        System.assertEquals(null, WalletService.getWalletForMember(member.Id));
    }

    @IsTest
    static void getWalletForMemberReturnsExistingWallet() {
        Member__c member = createMember('Existing Wallet Member');

        Wallet__c expected = [
            SELECT Id, Member__c
            FROM Wallet__c
            WHERE Member__c = :member.Id
            LIMIT 1
        ];

        Wallet__c actual = WalletService.getWalletForMember(member.Id);

        System.assertNotEquals(null, actual);
        System.assertEquals(expected.Id, actual.Id);
    }

    @IsTest
    static void getOrCreateWalletRejectsNullMemberId() {
        Boolean exceptionThrown = false;

        Test.startTest();
        try {
            WalletService.getOrCreateWallet(null);
        } catch (AuraHandledException e) {
            exceptionThrown = true;
        }
        Test.stopTest();

        System.assert(exceptionThrown, 'A null member ID must be rejected.');
    }

    @IsTest
    static void getOrCreateWalletRejectsDeletedMember() {
        Member__c member = createMember('Deleted Wallet Member');
        Id deletedMemberId = member.Id;
        delete member;

        Boolean exceptionThrown = false;

        Test.startTest();
        try {
            WalletService.getOrCreateWallet(deletedMemberId);
        } catch (AuraHandledException e) {
            exceptionThrown = true;
        }
        Test.stopTest();

        System.assert(exceptionThrown, 'A deleted member must be rejected.');
    }

    @IsTest
    static void getOrCreateWalletReturnsExistingWallet() {
        Member__c member = createMember('Existing Or Create Member');

        Wallet__c expected = [
            SELECT Id
            FROM Wallet__c
            WHERE Member__c = :member.Id
            LIMIT 1
        ];

        Test.startTest();
        Wallet__c actual = WalletService.getOrCreateWallet(member.Id);
        Test.stopTest();

        System.assertEquals(expected.Id, actual.Id);
        System.assertEquals(
            1,
            [SELECT COUNT() FROM Wallet__c WHERE Member__c = :member.Id]
        );
    }

    @IsTest
    static void getOrCreateWalletCreatesMissingWallet() {
        Member__c member = createMember('Missing Wallet Member');

        List<Wallet__c> existing = [
            SELECT Id FROM Wallet__c WHERE Member__c = :member.Id
        ];
        if (!existing.isEmpty()) {
            delete existing;
        }

        Test.startTest();
        Wallet__c created = WalletService.getOrCreateWallet(member.Id);
        Test.stopTest();

        System.assertNotEquals(null, created.Id);
        System.assertEquals(member.Id, created.Member__c);
        System.assertEquals(0, created.Balance__c);
        System.assertEquals('Active', created.Status__c);
        System.assertEquals(
            1,
            [SELECT COUNT() FROM Wallet__c WHERE Member__c = :member.Id]
        );
    }
}
