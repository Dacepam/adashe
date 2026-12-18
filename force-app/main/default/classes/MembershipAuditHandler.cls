public class MembershipAuditHandler {
    public static void rejectChanges(List<Membership_Activation_Audit__c> rows) {
        for (Membership_Activation_Audit__c row : rows) row.addError('Membership activation audit records are immutable and cannot be changed or deleted.');
    }
}
