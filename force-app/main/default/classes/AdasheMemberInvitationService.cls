public without sharing class AdasheMemberInvitationService {
    private static final Integer INVITATION_VALIDITY_DAYS = 7;

    public class InvitationResult {
        @AuraEnabled public Id invitationId { get; set; }
        @AuraEnabled public String email { get; set; }
        @AuraEnabled public Datetime expiresAt { get; set; }
    }

    @AuraEnabled
    public static InvitationResult inviteMember(Id memberId) {
        if (!FeatureManagement.checkPermission('Adashe_Platform_Admin')) {
            throw new AuraHandledException('Only an Adashe platform administrator can issue member invitations.');
        }
        if (memberId == null) {
            throw new AuraHandledException('Select a member before issuing an invitation.');
        }

        Member__c member = [
            SELECT Id, Name, Email__c, User__c
            FROM Member__c
            WHERE Id = :memberId
            LIMIT 1
            FOR UPDATE
        ];
        if (String.isBlank(member.Email__c)) {
            throw new AuraHandledException('The member must have an email address before an invitation can be issued.');
        }
        if (member.User__c != null) {
            throw new AuraHandledException('This member is already linked to a Salesforce login.');
        }

        List<Member_Invitation__c> pending = [
            SELECT Id
            FROM Member_Invitation__c
            WHERE Member__c = :member.Id AND Status__c = 'Pending'
            LIMIT 20
            FOR UPDATE
        ];
        for (Member_Invitation__c oldInvite : pending) {
            oldInvite.Status__c = 'Revoked';
        }
        if (!pending.isEmpty()) update pending;

        String token = generateToken();
        Datetime expiresAt = System.now().addDays(INVITATION_VALIDITY_DAYS);
        Member_Invitation__c invitation = new Member_Invitation__c(
            Member__c = member.Id,
            Email__c = member.Email__c.trim().toLowerCase(),
            Token_Hash__c = hashToken(token),
            Expires_At__c = expiresAt,
            Status__c = 'Pending'
        );
        insert invitation;

        Portal_Onboarding_Settings__mdt settings =
            Portal_Onboarding_Settings__mdt.getInstance('Default');
        if (settings == null || String.isBlank(settings.Portal_Network_Id__c) ||
            !Pattern.matches('[0-9A-Za-z]{15}([0-9A-Za-z]{3})?', settings.Portal_Network_Id__c)) {
            throw new AuraHandledException('Portal onboarding Network ID is not configured. Please contact the Adashe administrator.');
        }
        String registrationUrl = Network.getSelfRegUrl((Id) settings.Portal_Network_Id__c);
        if (String.isBlank(registrationUrl)) {
            throw new AuraHandledException('The Experience Cloud self-registration URL is not available for the configured site.');
        }
        String separator = registrationUrl.contains('?') ? '&' : '?';
        Messaging.SingleEmailMessage message = new Messaging.SingleEmailMessage();
        message.setToAddresses(new String[] { member.Email__c });
        message.setSubject('Your Adashe member portal invitation');
        message.setPlainTextBody(
            'Hello ' + member.Name + ',\n\n' +
            'You have been invited to activate your Adashe member portal access. ' +
            'Use this secure, single-use link before ' + expiresAt.format() + ':\n\n' +
            registrationUrl + separator + 'code=' + EncodingUtil.urlEncode(token, 'UTF-8') +
            '\n\nIf you did not expect this invitation, please contact your group administrator.'
        );
        Messaging.SendEmailResult[] results = Messaging.sendEmail(
            new Messaging.SingleEmailMessage[] { message }, false
        );
        if (results.isEmpty() || !results[0].isSuccess()) {
            String detail = results.isEmpty() ? 'No email result was returned.' : results[0].getErrors()[0].getMessage();
            throw new AuraHandledException('The invitation could not be emailed: ' + detail);
        }

        InvitationResult result = new InvitationResult();
        result.invitationId = invitation.Id;
        result.email = invitation.Email__c;
        result.expiresAt = expiresAt;
        return result;
    }

    @AuraEnabled
    public static void revokeInvitation(Id invitationId) {
        if (!FeatureManagement.checkPermission('Adashe_Platform_Admin')) {
            throw new AuraHandledException('Only an Adashe platform administrator can revoke invitations.');
        }
        if (invitationId == null) {
            throw new AuraHandledException('An invitation ID is required.');
        }
        Member_Invitation__c invitation = [
            SELECT Id, Status__c
            FROM Member_Invitation__c
            WHERE Id = :invitationId
            LIMIT 1
            FOR UPDATE
        ];
        if (invitation.Status__c != 'Pending') {
            throw new AuraHandledException('Only pending invitations can be revoked.');
        }
        invitation.Status__c = 'Revoked';
        update invitation;
    }

    @TestVisible
    static String generateToken() {
        String value = EncodingUtil.base64Encode(Crypto.generateAesKey(256));
        return value.replace('+', '-').replace('/', '_').replace('=', '');
    }

    @TestVisible
    static String hashToken(String token) {
        return EncodingUtil.convertToHex(
            Crypto.generateDigest('SHA-256', Blob.valueOf(token == null ? '' : token))
        );
    }
}