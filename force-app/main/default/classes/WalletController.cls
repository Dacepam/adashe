public with sharing class WalletController {

    private static void assertPlatformAdmin() {
        // Wallets and ledger entries are private member financial records.
        // Group administrators receive scoped group reporting through the
        // dashboard services, never direct wallet or ledger access.
        throw new AuraHandledException(
            'Wallet and ledger records are private to their member owners.'
        );
    }

    @AuraEnabled(cacheable=true)
    public static Wallet__c getMyWallet() {
        List<Member__c> members = [
            SELECT Id
            FROM Member__c
            WHERE User__c = :UserInfo.getUserId()
            WITH USER_MODE
            LIMIT 1
        ];

        if (members.isEmpty()) {
            return null;
        }

        List<Wallet__c> wallets = [
            SELECT Id, Name, Balance__c, Status__c, Member__c
            FROM Wallet__c
            WHERE Member__c = :members[0].Id
            WITH USER_MODE
            LIMIT 1
        ];

        return wallets.isEmpty() ? null : wallets[0];
    }

    @AuraEnabled(cacheable=true)
    public static List<Ledger_Entry__c> getMyEntries() {
        Wallet__c wallet = getMyWallet();

        if (wallet == null) {
            return new List<Ledger_Entry__c>();
        }

        return [
            SELECT Id, Name, Entry_Type__c, Category__c,
                   Amount__c, Balance_After__c, Reference__c,
                   Narration__c, CreatedDate
            FROM Ledger_Entry__c
            WHERE Wallet__c = :wallet.Id
            WITH USER_MODE
            ORDER BY CreatedDate DESC
        ];
    }

    @AuraEnabled(cacheable=true)
    public static List<Wallet__c> getAdminWallets() {
        assertPlatformAdmin();

        return [
            SELECT Id, Name, Balance__c, Status__c,
                   Member__c, Member__r.Name
            FROM Wallet__c
            WITH USER_MODE
            ORDER BY CreatedDate DESC
            LIMIT 200
        ];
    }

    @AuraEnabled(cacheable=true)
    public static List<Ledger_Entry__c> getEntriesForWallet(Id walletId) {
        assertPlatformAdmin();

        if (walletId == null) {
            return new List<Ledger_Entry__c>();
        }

        return [
            SELECT Id, Name, Entry_Type__c, Category__c,
                   Amount__c, Balance_After__c, Reference__c,
                   Narration__c, CreatedDate
            FROM Ledger_Entry__c
            WHERE Wallet__c = :walletId
            WITH USER_MODE
            ORDER BY CreatedDate DESC
            LIMIT 200
        ];
    }

    @AuraEnabled
    public static Ledger_Entry__c payContributionFromWallet(
        Id contributionId,
        Date paymentDate
    ) {
        return WalletContributionPaymentService.payContribution(
            contributionId,
            paymentDate
        );
    }

    @AuraEnabled(cacheable=true)
    public static Decimal getCurrentBalance() {
        Wallet__c wallet = getMyWallet();

        if (wallet == null) {
            return 0;
        }

        return WalletLedgerService.calculateBalance(wallet.Id);
    }
}
