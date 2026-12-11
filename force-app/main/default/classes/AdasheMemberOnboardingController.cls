public without sharing class AdasheMemberOnboardingController {
    @TestVisible private static String testPortalAccountId;
    @TestVisible private static Id testProvisionedUserId;
    public class RegistrationResult {
        @AuraEnabled public Boolean success { get; set; }
        @AuraEnabled public String message { get; set; }
    }

    @AuraEnabled
    public static String validateInvitation(String token) {
        if (String.isBlank(token)) {
            throw new AuraHandledException('An invitation code is required.');
        }
        Member_Invitation__c invitation = findValidInvitation(token);
        return invitation.Email__c;
    }

    @AuraEnabled
    public static RegistrationResult registerMember(
        String token,
        String firstName,
        String lastName,
        String email,
        String password,
        String confirmPassword
    ) {
        Savepoint sp = Database.setSavepoint();
        try {
            if (String.isBlank(firstName) || String.isBlank(lastName) ||
                String.isBlank(email) || String.isBlank(password)) {
                throw new AuraHandledException('Complete all required fields.');
            }
            if (password != confirmPassword) {
                throw new AuraHandledException('The passwords do not match.');
            }
            if (password.length() < 12) {
                throw new AuraHandledException('Choose a password with at least 12 characters.');
            }

            String normalizedEmail = email.trim().toLowerCase();
            Member_Invitation__c invitation = findValidInvitation(token);
            if (invitation.Email__c != normalizedEmail) {
                throw new AuraHandledException('The email address does not match this invitation.');
            }

            // Use the same lock order as invitation issuance: Member first, Invitation second.
            Member__c member = [
                SELECT Id, Email__c, User__c
                FROM Member__c
                WHERE Id = :invitation.Member__c
                LIMIT 1
                FOR UPDATE
            ];
            invitation = [
                SELECT Id, Member__c, Email__c, Token_Hash__c, Expires_At__c, Status__c
                FROM Member_Invitation__c
                WHERE Id = :invitation.Id
                LIMIT 1
                FOR UPDATE
            ];
            if (invitation.Status__c != 'Pending' || invitation.Expires_At__c <= System.now()) {
                throw new AuraHandledException('This invitation is invalid, expired or has already been used.');
            }
            if (member.User__c != null) {
                throw new AuraHandledException('This Adashe member already has a portal login.');
            }
            if (String.isBlank(member.Email__c) ||
                member.Email__c.trim().toLowerCase() != normalizedEmail) {
                throw new AuraHandledException('The member email has changed. Ask an administrator to issue a new invitation.');
            }

            Portal_Onboarding_Settings__mdt settings =
                Portal_Onboarding_Settings__mdt.getInstance('Default');
            String portalAccountId = settings == null ? null : settings.Portal_Account_Id__c;
            if (Test.isRunningTest() && !String.isBlank(testPortalAccountId)) {
                portalAccountId = testPortalAccountId;
            }
            if (String.isBlank(portalAccountId) ||
                !Pattern.matches('001[0-9A-Za-z]{12}([0-9A-Za-z]{3})?', portalAccountId)) {
                throw new AuraHandledException('Portal onboarding has not been configured. Please contact the Adashe administrator.');
            }

            User portalUser = new User();
            portalUser.Username = normalizedEmail;
            portalUser.Email = normalizedEmail;
            portalUser.FirstName = firstName.trim();
            portalUser.LastName = lastName.trim();
            portalUser.CommunityNickname = buildNickname(firstName, lastName);
            portalUser.EmailEncodingKey = 'UTF-8';
            portalUser.LanguageLocaleKey = 'en_US';
            portalUser.LocaleSidKey = 'en_US';
            portalUser.TimeZoneSidKey = 'Africa/Lagos';

            Id userId;
            if (Test.isRunningTest() && testProvisionedUserId != null) {
                userId = testProvisionedUserId;
            } else {
                userId = Site.createExternalUser(portalUser, portalAccountId, password);
            }
            if (userId == null) {
                throw new AuraHandledException('Salesforce could not create the portal login. Contact the Adashe administrator.');
            }

            PermissionSet walletAccess = [
                SELECT Id
                FROM PermissionSet
                WHERE Name = 'Adashe_Wallet_User'
                LIMIT 1
            ];
            List<PermissionSetAssignment> existingAccess = [
                SELECT Id
                FROM PermissionSetAssignment
                WHERE AssigneeId = :userId AND PermissionSetId = :walletAccess.Id
                LIMIT 1
            ];
            if (existingAccess.isEmpty()) {
                insert new PermissionSetAssignment(
                    AssigneeId = userId,
                    PermissionSetId = walletAccess.Id
                );
            }

            member.User__c = userId;
            update member;

            invitation.Status__c = 'Redeemed';
            invitation.Redeemed_At__c = System.now();
            invitation.Redeemed_User__c = userId;
            update invitation;

            RegistrationResult result = new RegistrationResult();
            result.success = true;
            result.message = 'Your Adashe portal account has been created. You can now sign in.';
            return result;
        } catch (Exception ex) {
            Database.rollback(sp);
            if (ex instanceof AuraHandledException) {
                throw (AuraHandledException) ex;
            }
            throw new AuraHandledException('Registration could not be completed. Please contact the Adashe administrator.');
        }
    }

    private static Member_Invitation__c findValidInvitation(String token) {
        if (String.isBlank(token) || token.length() > 256) {
            throw new AuraHandledException('This invitation is invalid or has expired.');
        }
        String hashValue = AdasheMemberInvitationService.hashToken(token);
        List<Member_Invitation__c> matches = [
            SELECT Id, Member__c, Email__c, Token_Hash__c, Expires_At__c, Status__c
            FROM Member_Invitation__c
            WHERE Token_Hash__c = :hashValue
            LIMIT 1
        ];
        if (matches.isEmpty()) {
            throw new AuraHandledException('This invitation is invalid or has expired.');
        }
        Member_Invitation__c invitation = matches[0];
        if (invitation.Status__c != 'Pending' || invitation.Expires_At__c <= System.now()) {
            throw new AuraHandledException('This invitation is invalid, expired or has already been used.');
        }
        return invitation;
    }

    private static String buildNickname(String firstName, String lastName) {
        String baseValue = (firstName == null ? '' : firstName) +
            (lastName == null ? '' : lastName);
        baseValue = baseValue.replaceAll('[^A-Za-z0-9]', '');
        if (baseValue.length() > 30) baseValue = baseValue.substring(0, 20);
        return baseValue + String.valueOf(Crypto.getRandomInteger()).replace('-', '').left(8);
    }
}