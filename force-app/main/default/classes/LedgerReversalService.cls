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
            markLinkedPayoutsReversed(original.Id);
            return existingReversals[0];
        }

        String reversalType = original.Entry_Type__c == 'Credit'
            ? 'Debit'
            : 'Credit';

        Ledger_Entry__c reversal = WalletLedgerService.postEntry(
            original.Wallet__c,
            reversalType,
            'Reversal',
            original.Amount__c,
            reversalReference,
            'Reversal of ' + original.Reference__c +
                '. Reason: ' + reason,
            original.Id
        );

        markLinkedPayoutsReversed(original.Id);
        return reversal;
    }

    // A payout remains historically settled, but its current financial
    // state must reflect that its linked wallet posting has been reversed.
    private static void markLinkedPayoutsReversed(Id originalEntryId) {
        List<Payout__c> linkedPayouts = [
            SELECT Id, Status__c
            FROM Payout__c
            WHERE Ledger_Entry__c = :originalEntryId
              AND Status__c = 'Paid'
            FOR UPDATE
        ];

        for (Payout__c payout : linkedPayouts) {
            payout.Status__c = 'Reversed';
        }

        if (!linkedPayouts.isEmpty()) {
            update linkedPayouts;
        }
    }
}