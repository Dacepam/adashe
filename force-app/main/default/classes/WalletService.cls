public without sharing class WalletService {

    /**
     * Creates one wallet for each supplied member who does not
     * already have one.
     *
     * Uses Member__c as the relationship key. No custom external
     * ID field is required.
     */
    public static void createWallets(List<Member__c> members) {
        if (members == null || members.isEmpty()) {
            return;
        }

        Set<Id> memberIds = new Set<Id>();

        for (Member__c member : members) {
            if (member.Id != null) {
                memberIds.add(member.Id);
            }
        }

        if (memberIds.isEmpty()) {
            return;
        }

        // Lock member records to reduce the possibility of
        // concurrent wallet creation for the same member.
        List<Member__c> lockedMembers = [
            SELECT Id
            FROM Member__c
            WHERE Id IN :memberIds
            FOR UPDATE
        ];

        Set<Id> existingMemberIds = new Set<Id>();

        for (Wallet__c wallet : [
            SELECT Id, Member__c
            FROM Wallet__c
            WHERE Member__c IN :memberIds
        ]) {
            existingMemberIds.add(wallet.Member__c);
        }

        List<Wallet__c> walletsToInsert = new List<Wallet__c>();

        for (Member__c member : lockedMembers) {
            if (!existingMemberIds.contains(member.Id)) {
                walletsToInsert.add(new Wallet__c(
                    Member__c = member.Id,
                    Balance__c = 0,
                    Status__c = 'Active'
                ));
            }
        }

        // Trusted provisioning: every new Member receives exactly one wallet.
        // Onboarding users are deliberately not granted Wallet__c create access.
        if (!walletsToInsert.isEmpty()) {
            insert as system walletsToInsert;
        }
    }

    /**
     * Retrieves the wallet belonging to a member.
     */
    public static Wallet__c getWalletForMember(Id memberId) {
        if (memberId == null) {
            return null;
        }

        List<Wallet__c> wallets = [
            SELECT Id, Name, Member__c, Balance__c, Status__c
            FROM Wallet__c
            WHERE Member__c = :memberId
            LIMIT 1
        ];

        return wallets.isEmpty() ? null : wallets[0];
    }

    /**
     * Retrieves an existing wallet or creates one if it does not exist.
     *
     * Trusted internal financial workflow only. This method deliberately
     * uses system mode because callers such as payout settlement must be
     * able to credit a member wallet without granting the acting Chairman
     * direct Wallet__c object or field permissions.
     *
     * Authorization must be enforced by the calling financial service.
     */
    public static Wallet__c getOrCreateWallet(Id memberId) {
        if (memberId == null) {
            throw new AuraHandledException('A member ID is required.');
        }

        // Lock the member before checking whether a wallet exists.
        List<Member__c> members = [
            SELECT Id
            FROM Member__c
            WHERE Id = :memberId
            WITH SYSTEM_MODE
            LIMIT 1
            FOR UPDATE
        ];

        if (members.isEmpty()) {
            throw new AuraHandledException('The specified member does not exist.');
        }

        // Do not call the permission-sensitive public member-facing method.
        // This private lookup is restricted to this trusted internal workflow.
        List<Wallet__c> wallets = [
            SELECT Id, Name, Member__c, Balance__c, Status__c
            FROM Wallet__c
            WHERE Member__c = :memberId
            WITH SYSTEM_MODE
            LIMIT 1
        ];

        if (!wallets.isEmpty()) {
            return wallets[0];
        }

        Wallet__c newWallet = new Wallet__c(
            Member__c = memberId,
            Balance__c = 0,
            Status__c = 'Active'
        );

        Database.insert(newWallet, AccessLevel.SYSTEM_MODE);

        return newWallet;
    }
}
