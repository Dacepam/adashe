public without sharing class AdashePortalUserMemberLinkService {
    public static void linkUsersToMembers(Map<Id, Id> userIdByContactId) {
        if (userIdByContactId == null || userIdByContactId.isEmpty()) return;

        // Materialize the map keys into a concrete Set. Binding keySet() directly can
        // produce an unresolved tmpVar bind in Salesforce's test query compiler.
        Set<Id> contactIds = new Set<Id>();
        contactIds.addAll(userIdByContactId.keySet());
        Map<Id, List<Member__c>> membersByContactId = new Map<Id, List<Member__c>>();
        for (Member__c member : [
            SELECT Id, Contact__c, User__c, Portal_Registration_Status__c
            FROM Member__c
            WHERE Contact__c IN :contactIds
        ]) {
            if (!membersByContactId.containsKey(member.Contact__c)) {
                membersByContactId.put(member.Contact__c, new List<Member__c>());
            }
            membersByContactId.get(member.Contact__c).add(member);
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