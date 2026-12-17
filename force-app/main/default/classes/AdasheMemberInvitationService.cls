public without sharing class AdasheMemberInvitationService {
    private static final Integer INVITATION_VALIDITY_DAYS = 7;

    @TestVisible
    private static Boolean suppressEmailQueueableForTest = false;
    @TestVisible
    private static String testPortalBaseUrl;


    public class InvitationResult {
        @AuraEnabled public Id invitationId { get; set; }
        @AuraEnabled public String email { get; set; }
        @AuraEnabled public Datetime expiresAt { get; set; }
        @AuraEnabled public String emailDeliveryStatus { get; set; }
    }

    @AuraEnabled
    public static InvitationResult inviteMember(Id memberId) {
        if (!isPlatformAdmin()) {
            throw new AuraHandledException('You are not authorized to issue member invitations.');
        }
        return issueInvitation(memberId);
    }

    // Server-side entry point for the group onboarding workflow.
    // It is deliberately not AuraEnabled and independently enforces scope.
    public static InvitationResult inviteMemberForGroup(Id memberId, Id groupId) {
        requireGroupInvitationAccess(groupId, memberId);
        return issueInvitation(memberId);
    }

    private static InvitationResult issueInvitation(Id memberId) {
        if (memberId == null) {
            throw new AuraHandledException('Select a member before issuing an invitation.');
        }

        Member__c member = [
            SELECT Id, Name, Email__c, User__c
            FROM Member__c
            WHERE Id = :memberId
            WITH SYSTEM_MODE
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
            WITH SYSTEM_MODE
            LIMIT 20
            FOR UPDATE
        ];
        for (Member_Invitation__c oldInvite : pending) {
            oldInvite.Status__c = 'Revoked';
        }
        if (!pending.isEmpty()) update as system pending;

        String token = generateToken();
        Datetime expiresAt = System.now().addDays(INVITATION_VALIDITY_DAYS);
        Member_Invitation__c invitation = new Member_Invitation__c(
            Member__c = member.Id,
            Email__c = member.Email__c.trim().toLowerCase(),
            Token_Hash__c = hashToken(token),
            Expires_At__c = expiresAt,
            Status__c = 'Pending',
            Email_Delivery_Status__c = 'Queued'
        );
        insert as system invitation;

        Portal_Onboarding_Settings__mdt settings =
            Portal_Onboarding_Settings__mdt.getInstance('Default');
        String portalBaseUrl = Test.isRunningTest() && !String.isBlank(testPortalBaseUrl)
            ? testPortalBaseUrl : settings == null ? null : settings.Portal_Base_URL__c;
        if (String.isBlank(portalBaseUrl)) {
            throw new AuraHandledException('The published Adashe portal URL is not configured. Please contact the Adashe administrator.');
        }

        portalBaseUrl = portalBaseUrl.trim();
        while (portalBaseUrl.endsWith('/')) {
            portalBaseUrl = portalBaseUrl.substring(0, portalBaseUrl.length() - 1);
        }
        if (!portalBaseUrl.toLowerCase().startsWith('https://') ||
            portalBaseUrl.contains('?') || portalBaseUrl.contains('#')) {
            throw new AuraHandledException('The published Adashe portal URL must be a valid HTTPS site base URL.');
        }

        String registrationUrl = buildRegistrationUrl(portalBaseUrl);
        String separator = '?';
        String messageBody =
            'Hello ' + member.Name + ',\n\n' +
            'You have been invited to activate your Adashe member portal access. ' +
            'Use this secure, single-use link before ' + expiresAt.format() + ':\n\n' +
            registrationUrl + separator + 'code=' + EncodingUtil.urlEncode(token, 'UTF-8') +
            '\n\nIf you did not expect this invitation, please contact your group administrator.';

        if (!suppressEmailQueueableForTest) {
            System.enqueueJob(new GmailApiEmailQueueable(
                invitation.Id,
                invitation.Email__c,
                'Your Adashe member portal invitation',
                messageBody
            ));
        }

        InvitationResult result = new InvitationResult();
        result.invitationId = invitation.Id;
        result.email = invitation.Email__c;
        result.expiresAt = expiresAt;
        result.emailDeliveryStatus = 'Queued';
        return result;
    }

    @TestVisible
    public static String buildRegistrationUrl(String portalBaseUrl) {
        if (String.isBlank(portalBaseUrl)) {
            throw new AuraHandledException(
                'The published Adashe portal URL must be configured.'
            );
        }

        String normalizedUrl = portalBaseUrl.trim();

        while (normalizedUrl.endsWith('/')) {
            normalizedUrl = normalizedUrl.substring(
                0, normalizedUrl.length() - 1
            );
        }

        if (!normalizedUrl.toLowerCase().startsWith('https://') ||
            normalizedUrl.contains('?') ||
            normalizedUrl.contains('#')) {
            throw new AuraHandledException(
                'The published Adashe portal URL must be a valid HTTPS site base URL.'
            );
        }

        return normalizedUrl + '/SelfRegister';
    }

    @AuraEnabled
    public static void revokeInvitation(Id invitationId) {
        if (!isPlatformAdmin()) {
            throw new AuraHandledException('You are not authorized to revoke member invitations.');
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

    private static Boolean isPlatformAdmin() {
        return FeatureManagement.checkPermission('Adashe_Platform_Admin');
    }

    private static void requireGroupInvitationAccess(Id groupId, Id memberId) {
        if (groupId == null || memberId == null) {
            throw new AuraHandledException('A group and member are required for a group invitation.');
        }

        List<Savings_Group__c> groups = [
            SELECT Id, OwnerId
            FROM Savings_Group__c
            WHERE Id = :groupId
            WITH SYSTEM_MODE
            LIMIT 1
        ];

        if (groups.isEmpty()) {
            throw new AuraHandledException('The selected group is unavailable.');
        }

        Boolean authorized = isPlatformAdmin() ||
            groups[0].OwnerId == UserInfo.getUserId();

        if (!authorized) {
            throw new AuraHandledException(
                'You are not authorized to issue invitations for this group.'
            );
        }

        List<Membership__c> memberships = [
            SELECT Id
            FROM Membership__c
            WHERE Savings_Group__c = :groupId
              AND Member__c = :memberId
            WITH SYSTEM_MODE
            LIMIT 1
        ];

        if (memberships.isEmpty()) {
            throw new AuraHandledException(
                'The member must belong to the selected group before an invitation can be issued.'
            );
        }
    }

    @TestVisible
    static String generateToken() {
        String value = EncodingUtil.base64Encode(Crypto.generateAesKey(256));
        return value.replace('+', '-').replace('/', '_').replace('=', '');
    }

    public static String hashToken(String token) {
        return EncodingUtil.convertToHex(
            Crypto.generateDigest('SHA-256', Blob.valueOf(token == null ? '' : token))
        );
    }
}
