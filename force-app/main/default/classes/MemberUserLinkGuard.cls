public without sharing class MemberUserLinkGuard {
    public static void validateUniqueUserLinks(
        List<Member__c> newMembers
    ) {
        Set<Id> userIdsToCheck = new Set<Id>();

        for (Member__c memberRecord : newMembers) {
            if (memberRecord.User__c != null) {
                userIdsToCheck.add(memberRecord.User__c);
                memberRecord.User_Link_Key__c = String.valueOf(memberRecord.User__c);
            } else {
                memberRecord.User_Link_Key__c = null;
            }
        }

        if (userIdsToCheck.isEmpty()) return;

        Map<Id, Id> firstMemberByUser = new Map<Id, Id>();

        for (Member__c memberRecord : newMembers) {
            if (memberRecord.User__c == null) continue;

            if (firstMemberByUser.containsKey(memberRecord.User__c)) {
                memberRecord.User__c.addError(
                    'This Salesforce User is already linked to another Adashe Member.'
                );
            } else {
                firstMemberByUser.put(memberRecord.User__c, memberRecord.Id);
            }
        }

        if (firstMemberByUser.isEmpty()) return;

        Map<Id, Member__c> linkedMembers = new Map<Id, Member__c>([
            SELECT Id, User__c
            FROM Member__c
            WHERE User__c IN :firstMemberByUser.keySet()
            WITH SYSTEM_MODE
        ]);

        for (Member__c existingMember : linkedMembers.values()) {
            Id candidateId = firstMemberByUser.get(existingMember.User__c);

            if (candidateId != existingMember.Id) {
                for (Member__c candidate : newMembers) {
                    if (candidate.Id == candidateId) {
                        candidate.User__c.addError(
                            'This Salesforce User is already linked to another Adashe Member.'
                        );
                    }
                }
            }
        }
    }
}
