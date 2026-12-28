public with sharing class MemberExperienceController {
    public class GroupRow {
        @AuraEnabled public Id membershipId { get; set; }
        @AuraEnabled public Id groupId { get; set; }
        @AuraEnabled public String groupName { get; set; }
        @AuraEnabled public Boolean groupDetailsAvailable { get; set; }
        @AuraEnabled public String groupDescription { get; set; }
        @AuraEnabled public String groupStatus { get; set; }
        @AuraEnabled public String membershipStatus { get; set; }
        @AuraEnabled public Date joinDate { get; set; }
        @AuraEnabled public Decimal contributionAmount { get; set; }
        @AuraEnabled public String frequency { get; set; }
        @AuraEnabled public String activeCycleName { get; set; }
        @AuraEnabled public Date cycleStartDate { get; set; }
        @AuraEnabled public Date cycleEndDate { get; set; }
        @AuraEnabled public Decimal cycleContributionAmount { get; set; }
        @AuraEnabled public String cycleFrequency { get; set; }
    }
    public class MemberProfile {
        @AuraEnabled public Id memberId { get; set; }
        @AuraEnabled public String name { get; set; }
        @AuraEnabled public String email { get; set; }
        @AuraEnabled public String phone { get; set; }
    }
    private static Member__c getLinkedMember() {
        List<Member__c> members = [
            SELECT Id, Name, Email__c, Phone__c
            FROM Member__c WHERE User__c = :UserInfo.getUserId()
            WITH USER_MODE LIMIT 2
        ];
        if (members.isEmpty()) throw new AuraHandledException('Your portal user is not linked to an Adashe member record.');
        if (members.size() > 1) throw new AuraHandledException('Your portal account has more than one linked member record. Contact Adashe support.');
        return members[0];
    }
    @AuraEnabled(cacheable=true)
    public static List<GroupRow> getMyGroups() {
        Member__c member = getLinkedMember();

        // Membership is controlled by the member record, so the member can
        // review their own membership history. Group details are fetched
        // separately in USER_MODE and appear only while group sharing grants
        // access (for example, an active membership or administrator role).
        List<Membership__c> memberships = [
            SELECT Id, Status__c, Join_Date__c, Savings_Group__c
            FROM Membership__c
            WHERE Member__c = :member.Id
            WITH USER_MODE
            ORDER BY Join_Date__c DESC
        ];

        Set<Id> groupIds = new Set<Id>();
        for (Membership__c membership : memberships) {
            if (membership.Savings_Group__c != null) groupIds.add(membership.Savings_Group__c);
        }

        Map<Id, Savings_Group__c> visibleGroupsById = new Map<Id, Savings_Group__c>();
        if (!groupIds.isEmpty()) {
            for (Savings_Group__c groupRecord : [
                SELECT Id, Name, Description__c, Status__c,
                       Contribution_Amount__c, Frequency__c
                FROM Savings_Group__c
                WHERE Id IN :groupIds
                WITH USER_MODE
            ]) {
                visibleGroupsById.put(groupRecord.Id, groupRecord);
            }
        }

        Map<Id, Savings_Cycle__c> activeCycleByGroup = new Map<Id, Savings_Cycle__c>();
        Set<Id> visibleGroupIds = visibleGroupsById.keySet();
        if (!visibleGroupIds.isEmpty()) {
            for (Savings_Cycle__c cycle : [
                SELECT Id, Name, Savings_Group__c, Start_Date__c, End_Date__c,
                       Contribution_Amount_Snapshot__c, Contribution_Frequency_Snapshot__c
                FROM Savings_Cycle__c
                WHERE Savings_Group__c IN :visibleGroupIds
                  AND Status__c = 'Active'
                WITH USER_MODE
                ORDER BY Start_Date__c DESC
            ]) {
                if (!activeCycleByGroup.containsKey(cycle.Savings_Group__c)) {
                    activeCycleByGroup.put(cycle.Savings_Group__c, cycle);
                }
            }
        }

        List<GroupRow> rows = new List<GroupRow>();
        for (Membership__c membership : memberships) {
            GroupRow row = new GroupRow();
            row.membershipId = membership.Id;
            row.groupId = membership.Savings_Group__c;
            row.membershipStatus = membership.Status__c;
            row.joinDate = membership.Join_Date__c;

            Savings_Group__c groupRecord = visibleGroupsById.get(membership.Savings_Group__c);
            row.groupDetailsAvailable = groupRecord != null;
            row.groupName = groupRecord == null ? 'Group details restricted' : groupRecord.Name;
            if (groupRecord != null) {
                row.groupDescription = groupRecord.Description__c;
                row.groupStatus = groupRecord.Status__c;
                row.contributionAmount = groupRecord.Contribution_Amount__c;
                row.frequency = groupRecord.Frequency__c;
            }

            Savings_Cycle__c cycle = activeCycleByGroup.get(membership.Savings_Group__c);
            if (cycle != null) {
                row.activeCycleName = cycle.Name;
                row.cycleStartDate = cycle.Start_Date__c;
                row.cycleEndDate = cycle.End_Date__c;
                row.cycleContributionAmount = cycle.Contribution_Amount_Snapshot__c;
                row.cycleFrequency = cycle.Contribution_Frequency_Snapshot__c;
            }
            rows.add(row);
        }
        return rows;
    }

    @AuraEnabled(cacheable=true)
    public static MemberProfile getMyProfile() {
        Member__c member = getLinkedMember();
        MemberProfile result = new MemberProfile();
        result.memberId = member.Id; result.name = member.Name;
        result.email = member.Email__c; result.phone = member.Phone__c;
        return result;
    }
    @AuraEnabled
    public static MemberProfile updateMyProfile(String email, String phone) {
        Member__c member = getLinkedMember();
        member.Email__c = String.isBlank(email) ? null : email.trim();
        member.Phone__c = String.isBlank(phone) ? null : phone.trim();
        SObjectAccessDecision decision = Security.stripInaccessible(AccessType.UPDATABLE, new List<SObject>{ member });
        if (!decision.getRemovedFields().isEmpty()) throw new AuraHandledException('Your profile permissions do not allow one or more requested changes.');
        // The record is resolved only through the authenticated user's User__c link.
        // No client-provided record id is accepted; DML is limited to Email__c and Phone__c.
        Database.update(decision.getRecords(), AccessLevel.SYSTEM_MODE);
        return getMyProfile();
    }
}