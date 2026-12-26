import { LightningElement, wire } from 'lwc';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getMyChairmanGroups from '@salesforce/apex/ChairmanJoinRequestController.getMyChairmanGroups';
import getPendingRequests from '@salesforce/apex/ChairmanJoinRequestController.getPendingRequests';
import decideJoinRequest from '@salesforce/apex/ChairmanJoinRequestController.decideJoinRequest';

export default class ChairmanJoinRequestManager extends LightningElement {
    selectedGroupId;
    requests = [];
    isLoading = false;
    isSaving = false;

    @wire(getMyChairmanGroups)
    groups;

    get groupOptions() {
        return (this.groups.data || []).map(group => ({
            label: group.groupName + (group.groupStatus === 'Active' ? '' : ' (Inactive)'),
            value: group.groupId
        }));
    }

    get hasRequests() {
        return this.requests.length > 0;
    }

    get errorMessage() {
        return this.groups.error?.body?.message || 'Unable to load your assigned groups.';
    }

    handleGroupChange(event) {
        this.selectedGroupId = event.detail.value;
        this.loadRequests();
    }

    async loadRequests() {
        if (!this.selectedGroupId) {
            this.requests = [];
            return;
        }
        this.isLoading = true;
        try {
            const rows = await getPendingRequests({ groupId: this.selectedGroupId });
            this.requests = rows.map(row => ({
                ...row,
                submittedLabel: row.submittedAt ? new Date(row.submittedAt).toLocaleString() : ''
            }));
        } catch (error) {
            this.requests = [];
            this.showToast('Unable to load requests', this.messageFrom(error), 'error');
        } finally {
            this.isLoading = false;
        }
    }

    handleApprove(event) {
        this.decide(event.currentTarget.dataset.id, 'Approved');
    }

    handleReject(event) {
        this.decide(event.currentTarget.dataset.id, 'Rejected');
    }

    async decide(requestId, decision) {
        const noteInput = this.template.querySelector('lightning-textarea[data-id="' + requestId + '"]');
        const decisionNotes = noteInput ? noteInput.value : null;
        this.isSaving = true;
        try {
            await decideJoinRequest({ requestId, decision, decisionNotes });
            this.showToast(
                decision === 'Approved' ? 'Membership created' : 'Request rejected',
                decision === 'Approved'
                    ? 'The member was added to the group. Existing activation and contribution scheduling rules have been applied.'
                    : 'The join request was rejected.',
                'success'
            );
            await this.loadRequests();
        } catch (error) {
            this.showToast('Decision not completed', this.messageFrom(error), 'error');
        } finally {
            this.isSaving = false;
        }
    }

    messageFrom(error) {
        return error?.body?.message || error?.message || 'An unexpected error occurred.';
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }
}