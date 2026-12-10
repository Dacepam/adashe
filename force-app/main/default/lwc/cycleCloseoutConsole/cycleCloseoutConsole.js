import { LightningElement, api, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import getCycleSummary from '@salesforce/apex/CycleOperationsController.getCycleSummary';
import closeCycle from '@salesforce/apex/CycleOperationsController.closeCycle';
import settleAllPayouts from '@salesforce/apex/CycleOperationsController.settleAllPayouts';

export default class CycleCloseoutConsole extends LightningElement {
    @api recordId;
    summary;
    errorMessage;
    isBusy = false;
    wiredSummary;

    get closeDisabled() {
        return this.isBusy || this.summary?.status !== 'Active';
    }

    get settleDisabled() {
        return this.isBusy || this.summary?.status !== 'Closed';
    }

    @wire(getCycleSummary, { cycleId: '$recordId' })
    wiredCycleSummary(result) {
        this.wiredSummary = result;
        if (result.data) {
            this.summary = result.data;
            this.errorMessage = undefined;
        } else if (result.error) {
            this.summary = undefined;
            this.errorMessage = this.reduceError(result.error);
        }
    }

    async handleClose() {
        this.isBusy = true;
        this.errorMessage = undefined;
        try {
            const payouts = await closeCycle({ cycleId: this.recordId });
            this.showToast('Cycle closed', `${payouts.length} payout obligations created.`, 'success');
            await refreshApex(this.wiredSummary);
        } catch (error) {
            this.errorMessage = this.reduceError(error);
            this.showToast('Cycle closeout failed', this.errorMessage, 'error');
        } finally {
            this.isBusy = false;
        }
    }

    async handleSettleAll() {
        this.isBusy = true;
        this.errorMessage = undefined;
        try {
            const payouts = await settleAllPayouts({ cycleId: this.recordId });
            this.showToast('Payout processing complete', `${payouts.length} payouts settled.`, 'success');
            await refreshApex(this.wiredSummary);
        } catch (error) {
            this.errorMessage = this.reduceError(error);
            this.showToast('Payout settlement failed', this.errorMessage, 'error');
        } finally {
            this.isBusy = false;
        }
    }

    showToast(title, message, variant) {
        this.dispatchEvent(new ShowToastEvent({ title, message, variant }));
    }

    reduceError(error) {
        if (Array.isArray(error?.body)) return error.body.map(item => item.message).join(', ');
        return error?.body?.message || error?.message || 'An unexpected error occurred.';
    }
}