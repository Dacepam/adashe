public with sharing class WalletLedgerService {

    public static Ledger_Entry__c credit(
        Id walletId,
        Decimal amount,
        String category,
        String reference,
        String narration
    ) {
        return postEntry(
            walletId, 'Credit', category, amount,
            reference, narration
        );
    }

    public static Ledger_Entry__c debit(
        Id walletId,
        Decimal amount,
        String category,
        String reference,
        String narration
    ) {
        return postEntry(
            walletId, 'Debit', category, amount,
            reference, narration
        );
    }

    public static Decimal calculateBalance(Id walletId) {
        if (walletId == null) {
            throw new AuraHandledException('A wallet is required.');
        }

        Decimal balance = 0;

        for (Ledger_Entry__c entry : [
            SELECT Entry_Type__c, Amount__c
            FROM Ledger_Entry__c
            WHERE Wallet__c = :walletId
            WITH SYSTEM_MODE
        ]) {
            if (entry.Entry_Type__c == 'Credit') {
                balance += entry.Amount__c;
            } else if (entry.Entry_Type__c == 'Debit') {
                balance -= entry.Amount__c;
            }
        }

        return balance;
    }

    public static Ledger_Entry__c postEntry(
        Id walletId,
        String entryType,
        String category,
        Decimal amount,
        String reference,
        String narration
    ) {
        return postEntry(walletId, entryType, category, amount, reference, narration, null);
    }

    // Reversal linkage is written at insertion time because ledger rows are immutable.
    public static Ledger_Entry__c postEntry(
        Id walletId,
        String entryType,
        String category,
        Decimal amount,
        String reference,
        String narration,
        Id reversalOfId
    ) {
        return postEntry(walletId, entryType, category, amount,
            reference, narration, reversalOfId, null);
    }

    public static Ledger_Entry__c debitContribution(
        Id walletId, Decimal amount, String reference,
        String narration, Id contributionId
    ) {
        return postEntry(walletId, 'Debit', 'Contribution', amount,
            reference, narration, null, contributionId);
    }

    public static Ledger_Entry__c postEntry(
        Id walletId,
        String entryType,
        String category,
        Decimal amount,
        String reference,
        String narration,
        Id reversalOfId,
        Id contributionId
    ) {
        if (walletId == null) {
            throw new AuraHandledException('A wallet is required.');
        }

        if (entryType != 'Credit' && entryType != 'Debit') {
            throw new AuraHandledException('Invalid ledger entry type.');
        }

        if (amount == null || amount <= 0) {
            throw new AuraHandledException(
                'The amount must be greater than zero.'
            );
        }

        if (String.isBlank(category) || String.isBlank(reference)) {
            throw new AuraHandledException(
                'A category and unique reference are required.'
            );
        }

        if (reference.length() > 80) {
            throw new AuraHandledException(
                'The ledger reference cannot exceed 80 characters.'
            );
        }

        // Fast idempotency check.
        List<Ledger_Entry__c> existing = [
            SELECT Id, Wallet__c, Entry_Type__c, Amount__c, Contribution__c,
                   Reversal_Of__c, Category__c, Reference__c, Balance_After__c
            FROM Ledger_Entry__c
            WHERE Reference__c = :reference
            WITH SYSTEM_MODE
            LIMIT 1
        ];

        if (!existing.isEmpty()) {
            if (existing[0].Wallet__c != walletId ||
                existing[0].Entry_Type__c != entryType ||
                existing[0].Amount__c != amount ||
                existing[0].Contribution__c != contributionId ||
                existing[0].Reversal_Of__c != reversalOfId) {
                throw new AuraHandledException(
                    'This reference has already been used for a different posting.'
                );
            }

            return existing[0];
        }

        // Serialize postings against the same wallet.
        Wallet__c wallet = [
            SELECT Id, Status__c, Balance__c
            FROM Wallet__c
            WHERE Id = :walletId
            WITH SYSTEM_MODE
            LIMIT 1
            FOR UPDATE
        ];

        if (wallet.Status__c != 'Active') {
            throw new AuraHandledException(
                'This wallet is not active and cannot be used.'
            );
        }

        // Recheck after obtaining the lock.
        existing = [
            SELECT Id, Wallet__c, Entry_Type__c, Amount__c, Contribution__c,
                   Reversal_Of__c, Category__c, Reference__c, Balance_After__c
            FROM Ledger_Entry__c
            WHERE Reference__c = :reference
            WITH SYSTEM_MODE
            LIMIT 1
        ];

        if (!existing.isEmpty()) {
            if (existing[0].Wallet__c != walletId ||
                existing[0].Entry_Type__c != entryType ||
                existing[0].Amount__c != amount ||
                existing[0].Contribution__c != contributionId ||
                existing[0].Reversal_Of__c != reversalOfId) {
                throw new AuraHandledException(
                    'This reference has already been used for a different posting.'
                );
            }

            return existing[0];
        }

        Decimal currentBalance = calculateBalance(walletId);

        if (entryType == 'Debit' && amount > currentBalance) {
            throw new AuraHandledException(
                'Insufficient wallet balance. Please top up your wallet.'
            );
        }

        Decimal newBalance = entryType == 'Credit'
            ? currentBalance + amount
            : currentBalance - amount;

        Ledger_Entry__c entry = new Ledger_Entry__c(
            Wallet__c = walletId,
            Entry_Type__c = entryType,
            Category__c = category,
            Amount__c = amount,
            Reference__c = reference,
            Narration__c = narration,
            Reversal_Of__c = reversalOfId,
            Contribution__c = contributionId,
            Balance_After__c = newBalance
        );

        try {
            Database.insert(entry, AccessLevel.SYSTEM_MODE);
        } catch (DmlException ex) {
            if (ex.getDmlStatusCode(0) == 'DUPLICATE_VALUE') {
                List<Ledger_Entry__c> duplicateEntries = [
                    SELECT Id, Wallet__c, Entry_Type__c, Amount__c,
                           Contribution__c, Reversal_Of__c,
                           Category__c, Reference__c, Balance_After__c
                    FROM Ledger_Entry__c
                    WHERE Reference__c = :reference
                    WITH SYSTEM_MODE
                    LIMIT 1
                ];

                if (!duplicateEntries.isEmpty() &&
                    duplicateEntries[0].Wallet__c == walletId &&
                    duplicateEntries[0].Entry_Type__c == entryType &&
                    duplicateEntries[0].Amount__c == amount &&
                    duplicateEntries[0].Contribution__c == contributionId &&
                    duplicateEntries[0].Reversal_Of__c == reversalOfId) {
                    return duplicateEntries[0];
                }
            }

            throw ex;
        }

        // Balance__c is a display snapshot. The ledger remains authoritative.
        wallet.Balance__c = newBalance;
        Database.update(wallet, AccessLevel.SYSTEM_MODE);

        return entry;
    }
}
