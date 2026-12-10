public with sharing class CycleReportingService {
    public class CycleSummary {
        @AuraEnabled public Id cycleId;
        @AuraEnabled public String cycleName;
        @AuraEnabled public String status;
        @AuraEnabled public Decimal contributionsPaid;
        @AuraEnabled public Decimal contributionsOutstanding;
        @AuraEnabled public Decimal payoutsPending;
        @AuraEnabled public Decimal payoutsPaid;
        @AuraEnabled public Integer contributionCount;
        @AuraEnabled public Integer payoutCount;
    }

    @AuraEnabled(cacheable=true)
    public static CycleSummary getCycleSummary(Id cycleId) {
        if (cycleId == null) throw new AuraHandledException('A Savings Cycle ID is required.');
        Savings_Cycle__c cycle = [
            SELECT Id, Name, Status__c, Savings_Group__r.Admin__c
            FROM Savings_Cycle__c WHERE Id = :cycleId LIMIT 1
        ];
        if (!FeatureManagement.checkPermission('Adashe_Platform_Admin') &&
            cycle.Savings_Group__r.Admin__c != UserInfo.getUserId()) {
            throw new AuraHandledException('You are not authorized to view this cycle summary.');
        }
        CycleSummary summary = new CycleSummary();
        summary.cycleId = cycle.Id;
        summary.cycleName = cycle.Name;
        summary.status = cycle.Status__c;
        summary.contributionsPaid = 0;
        summary.contributionsOutstanding = 0;
        summary.payoutsPending = 0;
        summary.payoutsPaid = 0;
        summary.contributionCount = 0;
        summary.payoutCount = 0;
        for (Contribution__c contribution : [
            SELECT Status__c, Amount_Due__c, Amount_Paid__c
            FROM Contribution__c WHERE Savings_Cycle__c = :cycleId
        ]) {
            summary.contributionCount++;
            if (contribution.Status__c == 'Paid') {
                summary.contributionsPaid += contribution.Amount_Paid__c == null ? 0 : contribution.Amount_Paid__c;
            } else if (contribution.Status__c != 'Waived') {
                summary.contributionsOutstanding += contribution.Amount_Due__c == null ? 0 : contribution.Amount_Due__c;
            }
        }
        for (Payout__c payout : [
            SELECT Status__c, Total__c FROM Payout__c WHERE Savings_Cycle__c = :cycleId
        ]) {
            summary.payoutCount++;
            if (payout.Status__c == 'Paid') summary.payoutsPaid += payout.Total__c == null ? 0 : payout.Total__c;
            else summary.payoutsPending += payout.Total__c == null ? 0 : payout.Total__c;
        }
        return summary;
    }
}