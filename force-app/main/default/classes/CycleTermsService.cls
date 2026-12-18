public without sharing class CycleTermsService {
    // Lock the group while capturing terms so a concurrent group edit cannot race activation.
    public static void capture(List<Savings_Cycle__c> cycles) {
        Set<Id> groupIds = new Set<Id>();
        for (Savings_Cycle__c cycle : cycles) groupIds.add(cycle.Savings_Group__c);
        groupIds.remove(null);
        Map<Id, Savings_Group__c> groups = new Map<Id, Savings_Group__c>([
            SELECT Id, Group_Type__c, Frequency__c, Contribution_Amount__c
            FROM Savings_Group__c WHERE Id IN :groupIds FOR UPDATE
        ]);
        for (Savings_Cycle__c cycle : cycles) {
            Savings_Group__c groupRecord = groups.get(cycle.Savings_Group__c);
            if (groupRecord == null || String.isBlank(groupRecord.Group_Type__c)
                || (groupRecord.Frequency__c != 'Weekly' && groupRecord.Frequency__c != 'Monthly')
                || groupRecord.Contribution_Amount__c == null || groupRecord.Contribution_Amount__c <= 0) {
                cycle.addError('A group with a type, supported frequency and positive contribution amount is required.');
                continue;
            }
            cycle.Group_Type_Snapshot__c = groupRecord.Group_Type__c;
            cycle.Contribution_Frequency_Snapshot__c = groupRecord.Frequency__c;
            cycle.Contribution_Amount_Snapshot__c = groupRecord.Contribution_Amount__c;
            cycle.Terms_Locked__c = true;
        }
    }

    public static Boolean snapshotsChanged(Savings_Cycle__c prior, Savings_Cycle__c current) {
        return prior.Group_Type_Snapshot__c != current.Group_Type_Snapshot__c
            || prior.Contribution_Frequency_Snapshot__c != current.Contribution_Frequency_Snapshot__c
            || prior.Contribution_Amount_Snapshot__c != current.Contribution_Amount_Snapshot__c;
    }
}
