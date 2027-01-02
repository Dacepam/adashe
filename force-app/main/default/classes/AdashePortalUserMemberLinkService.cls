public without sharing class AdashePortalUserMemberLinkService {
    public static void linkUsersToMembers(Map<Id, Id> userIdByContactId) {
        if (userIdByContactId == null || userIdByContactId.isEmpty()) return;

        // Use dynamic SOQL with a Salesforce ID literal. A scalar bind in this
        // loop is being compiled as tmpVar1 during deployment validation.
        Map<Id, List<Member__c>> membersByContactId = new Map<Id, List<Member__c>>();
        for (Id contactId : userIdByContactId.keySet()) {
            String contactIdLiteral = String.escapeSingleQuotes(String.valueOf(contactId));
            String queryText =
                'SELECT Id, Contact__c, User__c, Portal_Registration_Status__c ' +
                'FROM Member__c WHERE Contact__c = \''
                + contactIdLiteral + '\'';
            List<Member__c> matchingMembers = Database.query(queryText, AccessLevel.SYSTEM_MODE);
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

        // These are server-managed relationship and lifecycle fields. Explicit
        // SYSTEM_MODE prevents an inherited USER_MODE registration transaction
        // from applying portal-user field permissions to this internal update.
        if (!membersToUpdate.isEmpty()) {
            Database.update(membersToUpdate, AccessLevel.SYSTEM_MODE);
        }
    }
}