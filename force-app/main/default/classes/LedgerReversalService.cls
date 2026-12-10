public with sharing class LedgerReversalService {

    public static Ledger_Entry__c reverseEntry(
        Id originalEntryId,
        String reason
    ) {
        if (originalEntryId == null) {
            throw new AuraHandledException(
                'The original ledger entry is required.'
            );
        }

        // Lock the original entry so concurrent reversal requests serialize.
        Ledger_Entry__c original = [
            SELECT Id, Wallet__c, Entry_Type__c, Category__c,
                   Amount__c, Reference__c
            FROM Ledger_Entry__c
            WHERE Id = :originalEntryId
            LIMIT 1
            FOR UPDATE
        ];

        // The unique reference provides deterministic reversal idempotency.
        String reversalReference = 'REV-' + String.valueOf(original.Id);

        List<Ledger_Entry__c> existingReversals = [
            SELECT Id, Wallet__c, Entry_Type__c, Amount__c,
                   Reference__c, Balance_After__c
            FROM Ledger_Entry__c
            WHERE Reference__c = :reversalReference
            LIMIT 1
        ];

        if (!existingReversals.isEmpty()) {
            return existingReversals[0];
        }

        String reversalType = original.Entry_Type__c == 'Credit'
            ? 'Debit'
            : 'Credit';

        return WalletLedgerService.postEntry(
            original.Wallet__c,
            reversalType,
            'Reversal',
            original.Amount__c,
            reversalReference,
            'Reversal of ' + original.Reference__c +
                '. Reason: ' + reason,
            original.Id
        );
    }
}
