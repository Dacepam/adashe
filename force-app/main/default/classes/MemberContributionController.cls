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
    }

    @AuraEnabled(cacheable=true)
    public static List<ContributionRow> getMyContributions() {
        List<ContributionRow> rows = new List<ContributionRow>();

        List<Contribution__c> records = [
            SELECT Id, Name, Due_Date__c, Paid_Date__c,
                   Amount_Due__c, Amount_Paid__c,
                   Status__c, Interest_Eligible__c,
                   Savings_Cycle__r.Savings_Group__r.Name,
                   Membership__r.Member__r.User__c
            FROM Contribution__c
            WHERE Membership__r.Member__r.User__c = :UserInfo.getUserId()
            WITH SYSTEM_MODE
            ORDER BY Due_Date__c DESC
        ];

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
            rows.add(row);
        }

        return rows;
    }
}
