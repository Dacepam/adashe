import { LightningElement, api } from 'lwc';
import inviteMember from '@salesforce/apex/AdasheMemberInvitationService.inviteMember';

export default class MemberInvitationAdmin extends LightningElement {
    @api recordId;
    isLoading = false;
    message = '';
    errorMessage = '';

    async handleInvite() {
        this.message = '';
        this.errorMessage = '';
        if (!this.recordId) {
            this.errorMessage = 'Open this panel from an Adashe Member record.';
            return;
        }
        this.isLoading = true;
        try {
            const result = await inviteMember({ memberId: this.recordId });
            this.message = `Invitation sent to ${result.email}. It expires ${new Date(result.expiresAt).toLocaleString()}.`;
        } catch (error) {
            this.errorMessage = error?.body?.message || 'The invitation could not be sent.';
        } finally {
            this.isLoading = false;
        }
    }
}