public without sharing class PayoutSettlementService {
    public static Payout__c settle(Id payoutId) {
        if (payoutId == null) throw new AuraHandledException('A payout ID is required.');
        Payout__c payout = [
            SELECT Id, Savings_Cycle__c, Membership__c, Principal__c, Interest__c,
                   Total__c, Status__c, Paid_Date__c, Payout_Key__c,
                   Membership__r.Member__c,
                   Savings_Cycle__r.Status__c,
                   Savings_Cycle__r.Savings_Group__c
            FROM Payout__c WHERE Id = :payoutId LIMIT 1 FOR UPDATE
        ];
        GroupOperationAuthorization.requireChairmanFinancialAuthority(payout.Savings_Cycle__r.Savings_Group__c);
        if (payout.Status__c == 'Paid') return payout;
        if (payout.Status__c != 'Pending' && payout.Status__c != 'Failed') {
            throw new AuraHandledException('Only Pending or Failed payouts can be settled.');
        }
        if (payout.Savings_Cycle__r.Status__c != 'Closed' &&
            payout.Savings_Cycle__r.Status__c != 'Paid Out') {
            throw new AuraHandledException('The savings cycle must be Closed before payout settlement.');
        }
        if (payout.Membership__r.Member__c == null) {
            throw new AuraHandledException('The payout membership has no linked member.');
        }
        if (payout.Total__c == null || payout.Total__c <= 0 ||
            String.isBlank(payout.Payout_Key__c)) {
            throw new AuraHandledException('The payout amount or idempotency key is invalid.');
        }

        Savepoint sp = Database.setSavepoint();
        try {
            Wallet__c wallet = WalletService.getOrCreateWallet(payout.Membership__r.Member__c);
            String ledgerReference = 'PAYOUT:' + payout.Payout_Key__c;
            WalletLedgerService.postEntry(
                wallet.Id, 'Credit', 'Payout', payout.Total__c,
                ledgerReference, 'Savings cycle payout ' + payout.Payout_Key__c
            );
            payout.Status__c = 'Paid';
            payout.Paid_Date__c = Date.today();
            update payout;
            if ([SELECT COUNT() FROM Payout__c
                 WHERE Savings_Cycle__c = :payout.Savings_Cycle__c AND Status__c != 'Paid'] == 0) {
                Savings_Cycle__c cycle = [
                    SELECT Id, Status__c FROM Savings_Cycle__c
                    WHERE Id = :payout.Savings_Cycle__c LIMIT 1 FOR UPDATE
                ];
                if (cycle.Status__c == 'Closed') {
                    SavingsCycleTriggerHandler.payoutCompletionInProgress = true;
                    cycle.Status__c = 'Paid Out';
                    update cycle;
                }
            }
            System.enqueueJob(new PayoutNotificationJob(payout.Id));
            return payout;
        } catch (Exception e) {
            Database.rollback(sp);
            throw new AuraHandledException('Payout settlement failed: ' + e.getMessage());
        } finally {
            SavingsCycleTriggerHandler.payoutCompletionInProgress = false;
        }
    }

    public static List<Payout__c> settleAll(Id cycleId) {
        if (cycleId == null) throw new AuraHandledException('A Savings Cycle ID is required.');
        Savings_Cycle__c cycle = [
            SELECT Savings_Group__c FROM Savings_Cycle__c
            WHERE Id = :cycleId WITH SYSTEM_MODE LIMIT 1
        ];
        GroupOperationAuthorization.requireChairmanFinancialAuthority(cycle.Savings_Group__c);
        List<Payout__c> pending = [
            SELECT Id FROM Payout__c
            WHERE Savings_Cycle__c = :cycleId AND Status__c IN ('Pending', 'Failed')
            ORDER BY CreatedDate
        ];
        List<Payout__c> settled = new List<Payout__c>();
        for (Payout__c payout : pending) settled.add(settle(payout.Id));
        return settled;
    }
}
