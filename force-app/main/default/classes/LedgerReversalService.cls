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
                   Amount__c, Reference__c, Contribution__c
            FROM Ledger_Entry__c
            WHERE Id = :originalEntryId
            WITH SYSTEM_MODE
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
            WITH SYSTEM_MODE
            LIMIT 1
        ];

        if (!existingReversals.isEmpty()) {
            markLinkedPayoutReversed(original.Reference__c);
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
            original.Id,
            original.Contribution__c
        );

        markLinkedPayoutReversed(original.Reference__c);
        return reversal;
    }

    // Payout postings use PAYOUT:<Payout_Key__c> as their unique ledger
    // reference. Resolve the payout through that stable key instead of
    // depending on an optional lookup field on Payout__c.
    private static void markLinkedPayoutReversed(String originalReference) {
        if (String.isBlank(originalReference) ||
            !originalReference.startsWith('PAYOUT:')) {
            return;
        }

        String payoutKey = originalReference.substring('PAYOUT:'.length());
        if (String.isBlank(payoutKey)) {
            return;
        }

        List<Payout__c> linkedPayouts = [
            SELECT Id, Status__c
            FROM Payout__c
            WHERE Payout_Key__c = :payoutKey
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
