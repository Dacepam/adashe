public without sharing class MemberOnboardingMatchService {
    // This narrow cross-record lookup exists only for staff email deduplication.
    // It returns no names, contact details, financial data or membership data.
    public static List<Member__c> findByEmails(Set<String> normalizedEmails) {
        if (!FeatureManagement.checkPermission('Adashe_Member_Onboarding') &&
            !FeatureManagement.checkPermission('Adashe_Platform_Admin')) {
            throw new AuraHandledException('You are not authorized to match member records for onboarding.');
        }
        if (normalizedEmails == null || normalizedEmails.isEmpty()) return new List<Member__c>();
        return [SELECT Id, Email__c, User__c FROM Member__c
            WHERE Email__c IN :normalizedEmails WITH SYSTEM_MODE];
    }
}
