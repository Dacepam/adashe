public without sharing class AdashePortalUserMemberLinkService {
    public static void linkUsersToMembers(Map<Id, Id> userIdByContactId) {
        if (userIdByContactId == null || userIdByContactId.isEmpty()) return;

        // Query by scalar Contact IDs. Avoid collection binds here because
        // Salesforce's test compiler can mis-resolve them as tmpVar1.
        Map<Id, List<Member__c>> membersByContactId = new Map<Id, List<Member__c>>();
        for (Id contactId : userIdByContactId.keySet()) {
            List<Member__c> matchingMembers = [
                SELECT Id, Contact__c, User__c, Portal_Registration_Status__c
                FROM Member__c
                WHERE Contact__c = :contactId
            ];
            if (!matchingMembers.isEmpty()) {
                membersByContactId.put(contactId, matchingMembers);
            }
        }

        List<Member__c> membersToUpdate = new List<Member__c>();
        for (Id contactId : userIdByContactId.keySet()) {
            List<Member__c> matchingMembers = membersByContactId.get(contactId);
            if (matchingMembers == null || matchingMembers.size() != 1) continue;

            Member__c member = matchingMembers[0];
            Id portalUserId = userIdByContactId.get(contactId);
            if (member.User__c != null && member.User__c != portalUserId) continue;

            member.User__c = portalUserId;
            member.Portal_Registration_Status__c = 'Registered';
            membersToUpdate.add(member);
        }

        if (!membersToUpdate.isEmpty()) update membersToUpdate;
    }
}