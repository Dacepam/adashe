trigger AdashePortalUserMemberLink on User (after insert, after update) {
    Map<Id, Id> userIdByContactId = new Map<Id, Id>();

    for (User portalUser : Trigger.new) {
        Boolean contactChanged = Trigger.isInsert ||
            (Trigger.isUpdate && Trigger.oldMap.get(portalUser.Id).ContactId != portalUser.ContactId);
        if (contactChanged && portalUser.ContactId != null) {
            userIdByContactId.put(portalUser.ContactId, portalUser.Id);
        }
    }

    if (!userIdByContactId.isEmpty()) {
        AdashePortalUserMemberLinkService.linkUsersToMembers(userIdByContactId);
    }
}