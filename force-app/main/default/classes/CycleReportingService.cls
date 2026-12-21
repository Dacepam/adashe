public without sharing class CycleReportingService {
    public class CycleSummary {
        @AuraEnabled public Id cycleId { get; set; }
        @AuraEnabled public String cycleName { get; set; }
        @AuraEnabled public String status { get; set; }
        @AuraEnabled public Decimal contributionsPaid { get; set; }
        @AuraEnabled public Decimal contributionsOutstanding { get; set; }
        @AuraEnabled public Decimal payoutsPending { get; set; }
        @AuraEnabled public Decimal payoutsPaid { get; set; }
        @AuraEnabled public Decimal payoutsFailed { get; set; }
        @AuraEnabled public Decimal payoutsReversed { get; set; }
        @AuraEnabled public Integer contributionCount { get; set; }
        @AuraEnabled public Integer payoutCount { get; set; }
    }

    @AuraEnabled(cacheable=true)
    public static CycleSummary getCycleSummary(Id cycleId) {
        if (cycleId == null) throw new AuraHandledException('A Savings Cycle ID is required.');
        List<Savings_Cycle__c> cycles = [
            SELECT Id, Name, Status__c, Savings_Group__c
            FROM Savings_Cycle__c
            WHERE Id = :cycleId
            WITH SYSTEM_MODE
            LIMIT 1
        ];
        if (cycles.isEmpty()) {
            throw new AuraHandledException('The requested savings cycle is unavailable.');
        }
        Savings_Cycle__c cycle = cycles[0];
        GroupOperationAuthorization.requireAdministrator(cycle.Savings_Group__c);
        CycleSummary summary = new CycleSummary();
        summary.cycleId = cycle.Id;
        summary.cycleName = cycle.Name;
        summary.status = cycle.Status__c;
        summary.contributionsPaid = 0;
        summary.contributionsOutstanding = 0;
        summary.payoutsPending = 0;
        summary.payoutsPaid = 0;
        summary.payoutsFailed = 0;
        summary.payoutsReversed = 0;
        summary.contributionCount = 0;
        summary.payoutCount = 0;
        List<Contribution__c> cycleContributions = [
            SELECT Id, Status__c, Amount_Due__c, Amount_Paid__c
            FROM Contribution__c
            WHERE Savings_Cycle__c = :cycleId
            WITH USER_MODE
        ];
        for (Contribution__c contribution : cycleContributions) {
            summary.contributionCount++;
            if (contribution.Status__c != 'Waived') {
                Decimal paidAmount = contribution.Amount_Paid__c == null
                    ? 0 : contribution.Amount_Paid__c;
                Decimal dueAmount = contribution.Amount_Due__c == null
                    ? 0 : contribution.Amount_Due__c;
                summary.contributionsPaid += paidAmount;
                if (contribution.Status__c != 'Paid') {
                    Decimal outstandingAmount = dueAmount - paidAmount;
                    if (outstandingAmount > 0) {
                        summary.contributionsOutstanding += outstandingAmount;
                    }
                }
            }
        }
        for (Payout__c payout : [
            SELECT Status__c, Total__c FROM Payout__c WHERE Savings_Cycle__c = :cycleId
            WITH USER_MODE
        ]) {
            summary.payoutCount++;
            Decimal payoutAmount = payout.Total__c == null ? 0 : payout.Total__c;
            if (payout.Status__c == 'Paid') {
                summary.payoutsPaid += payoutAmount;
            } else if (payout.Status__c == 'Pending') {
                summary.payoutsPending += payoutAmount;
            } else if (payout.Status__c == 'Failed') {
                summary.payoutsFailed += payoutAmount;
            } else if (payout.Status__c == 'Reversed') {
                summary.payoutsReversed += payoutAmount;
            }
        }

        // Ledger reversals are authoritative. Reversing a contribution debit
        // does not rewrite the immutable original entry or its contribution
        // snapshot, so reflect linked reversal entries in the cycle totals.
        // This system-mode ledger read is intentionally group-scoped above;
        // portal administrators never receive direct Ledger_Entry__c access.
        List<AggregateResult> reversalTotals = [
            SELECT SUM(Amount__c) reversedAmount
            FROM Ledger_Entry__c
            WHERE Contribution__r.Savings_Cycle__c = :cycleId
              AND Contribution__c != null
              AND Category__c = 'Reversal'
            WITH SYSTEM_MODE
        ];
        Decimal reversedAmount = reversalTotals.isEmpty() ||
            reversalTotals[0].get('reversedAmount') == null
            ? 0 : (Decimal)reversalTotals[0].get('reversedAmount');
        if (reversedAmount > 0) {
            summary.contributionsPaid = Math.max(
                summary.contributionsPaid - reversedAmount, 0
            );
            summary.contributionsOutstanding += reversedAmount;
        }

        // Older contribution ledger entries can lack Contribution__c while
        // retaining the deterministic CONTRIB-<Id> reference. Resolve only
        // those legacy debits so their reversals are not double-counted.
        Map<String, Id> contributionByReference = new Map<String, Id>();
        Set<String> legacyReferences = new Set<String>();
        for (Contribution__c contribution : cycleContributions) {
            if (contribution.Status__c != 'Waived' &&
                contribution.Amount_Paid__c != null &&
                contribution.Amount_Paid__c > 0) {
                String reference = 'CONTRIB-' + String.valueOf(contribution.Id);
                legacyReferences.add(reference);
                contributionByReference.put(reference, contribution.Id);
            }
        }
        Map<Id, Id> legacyOriginals = new Map<Id, Id>();
        if (!legacyReferences.isEmpty()) {
            for (Ledger_Entry__c originalEntry : [
                SELECT Id, Reference__c
                FROM Ledger_Entry__c
                WHERE Reference__c IN :legacyReferences
                  AND Category__c = 'Contribution'
                  AND Entry_Type__c = 'Debit'
                  AND Contribution__c = null
                WITH SYSTEM_MODE
            ]) {
                Id contributionId = contributionByReference.get(
                    originalEntry.Reference__c
                );
                if (contributionId != null) {
                    legacyOriginals.put(originalEntry.Id, contributionId);
                }
            }
        }
        if (!legacyOriginals.isEmpty()) {
            Map<Id, Decimal> legacyReversedByContribution =
                new Map<Id, Decimal>();
            for (Ledger_Entry__c reversal : [
                SELECT Reversal_Of__c, Amount__c
                FROM Ledger_Entry__c
                WHERE Reversal_Of__c IN :legacyOriginals.keySet()
                  AND Category__c = 'Reversal'
                  AND Contribution__c = null
                WITH SYSTEM_MODE
            ]) {
                Id contributionId = legacyOriginals.get(reversal.Reversal_Of__c);
                legacyReversedByContribution.put(
                    contributionId,
                    (legacyReversedByContribution.containsKey(contributionId)
                        ? legacyReversedByContribution.get(contributionId) : 0) +
                        (reversal.Amount__c == null ? 0 : reversal.Amount__c)
                );
            }
            Decimal legacyReversedTotal = 0;
            for (Decimal amount : legacyReversedByContribution.values()) {
                legacyReversedTotal += amount;
            }
            if (legacyReversedTotal > 0) {
                summary.contributionsPaid = Math.max(
                    summary.contributionsPaid - legacyReversedTotal, 0
                );
                summary.contributionsOutstanding += legacyReversedTotal;
            }
        }
        return summary;
    }
}