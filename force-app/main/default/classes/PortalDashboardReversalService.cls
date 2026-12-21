public without sharing class PortalDashboardReversalService {

    public static Map<Id, Decimal> getReversedAmountsByContribution(
        List<Contribution__c> contributions
    ) {
        Map<Id, Decimal> result = new Map<Id, Decimal>();
        if (contributions == null || contributions.isEmpty()) return result;

        Set<Id> contributionIds = new Set<Id>();
        Set<String> references = new Set<String>();
        Map<String, Id> contributionByReference = new Map<String, Id>();
        for (Contribution__c contribution : contributions) {
            Decimal paid = contribution.Amount_Paid__c == null
                ? 0 : contribution.Amount_Paid__c;
            if (contribution.Status__c == 'Waived' || paid <= 0) continue;
            contributionIds.add(contribution.Id);
            String reference = 'CONTRIB-' + String.valueOf(contribution.Id);
            references.add(reference);
            contributionByReference.put(reference, contribution.Id);
        }
        if (contributionIds.isEmpty()) return result;

        for (AggregateResult row : [
            SELECT Contribution__c contributionId, SUM(Amount__c) reversedAmount
            FROM Ledger_Entry__c
            WHERE Contribution__c IN :contributionIds
              AND Category__c = 'Reversal'
            WITH SYSTEM_MODE
            GROUP BY Contribution__c
        ]) {
            result.put(
                (Id)row.get('contributionId'),
                (Decimal)row.get('reversedAmount')
            );
        }

        Map<Id, Id> legacyOriginals = new Map<Id, Id>();
        for (Ledger_Entry__c originalEntry : [
            SELECT Id, Reference__c
            FROM Ledger_Entry__c
            WHERE Reference__c IN :references
              AND Category__c = 'Contribution'
              AND Entry_Type__c = 'Debit'
              AND Contribution__c = null
            WITH SYSTEM_MODE
        ]) {
            Id contributionId = contributionByReference.get(originalEntry.Reference__c);
            if (contributionId != null) {
                legacyOriginals.put(originalEntry.Id, contributionId);
            }
        }
        if (!legacyOriginals.isEmpty()) {
            for (AggregateResult row : [
                SELECT Reversal_Of__c originalEntryId, SUM(Amount__c) reversedAmount
                FROM Ledger_Entry__c
                WHERE Reversal_Of__c IN :legacyOriginals.keySet()
                  AND Category__c = 'Reversal'
                  AND Contribution__c = null
                WITH SYSTEM_MODE
                GROUP BY Reversal_Of__c
            ]) {
                Id contributionId = legacyOriginals.get((Id)row.get('originalEntryId'));
                Decimal existing = result.containsKey(contributionId)
                    ? result.get(contributionId) : 0;
                Decimal reversed = (Decimal)row.get('reversedAmount');
                result.put(contributionId, existing + (reversed == null ? 0 : reversed));
            }
        }
        return result;
    }
}
