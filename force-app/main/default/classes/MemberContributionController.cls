public with sharing class MemberContributionController {
    public class ContributionRow {
        @AuraEnabled public Id id;
        @AuraEnabled public String contributionNumber;
        @AuraEnabled public String groupName;
        @AuraEnabled public Date dueDate;
        @AuraEnabled public Date paidDate;
        @AuraEnabled public Decimal amountDue;
        @AuraEnabled public Decimal amountPaid;
        @AuraEnabled public String status;
        @AuraEnabled public Boolean interestEligible;
        @AuraEnabled public String cycleName;
        @AuraEnabled public Date cycleStartDate;
        @AuraEnabled public Date cycleEndDate;
        @AuraEnabled public Decimal netAmountPaid;
        @AuraEnabled public Decimal outstandingAmount;
    }

    @AuraEnabled(cacheable=true)
    public static List<ContributionRow> getMyContributions() {
        List<ContributionRow> rows = new List<ContributionRow>();

        List<Contribution__c> records = [
            SELECT Id, Name, Due_Date__c, Paid_Date__c,
                   Amount_Due__c, Amount_Paid__c,
                   Status__c, Interest_Eligible__c,
                   Savings_Cycle__r.Name, Savings_Cycle__r.Start_Date__c,
                   Savings_Cycle__r.End_Date__c, Savings_Cycle__r.Savings_Group__r.Name,
                   Membership__r.Member__r.User__c
            FROM Contribution__c
            WHERE Membership__r.Member__r.User__c = :UserInfo.getUserId()
            WITH SYSTEM_MODE
            ORDER BY Due_Date__c DESC
        ];

        Map<Id, Decimal> reversedAmounts = PortalDashboardReversalService.getReversedAmountsByContribution(records);
        for (Contribution__c record : records) {
            ContributionRow row = new ContributionRow();
            row.id = record.Id;
            row.contributionNumber = record.Name;
            row.groupName = record.Savings_Cycle__r.Savings_Group__r.Name;
            row.dueDate = record.Due_Date__c;
            row.paidDate = record.Paid_Date__c;
            row.amountDue = record.Amount_Due__c;
            row.amountPaid = record.Amount_Paid__c;
            row.status = record.Status__c;
            row.interestEligible = record.Interest_Eligible__c;
            row.cycleName = record.Savings_Cycle__r.Name;
            row.cycleStartDate = record.Savings_Cycle__r.Start_Date__c;
            row.cycleEndDate = record.Savings_Cycle__r.End_Date__c;
            Decimal paid = record.Amount_Paid__c == null ? 0 : record.Amount_Paid__c;
            Decimal reversed = reversedAmounts.containsKey(record.Id) ? reversedAmounts.get(record.Id) : 0;
            row.netAmountPaid = Math.max(paid - reversed, 0);
            Decimal due = record.Amount_Due__c == null ? 0 : record.Amount_Due__c;
            row.outstandingAmount = record.Status__c == 'Waived' ? 0 : Math.max(due - row.netAmountPaid, 0);
            rows.add(row);
        }

        return rows;
    }
}
