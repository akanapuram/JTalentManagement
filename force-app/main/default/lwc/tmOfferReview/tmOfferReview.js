import { LightningElement, api, wire, track } from 'lwc';
import getOffer from '@salesforce/apex/TM_OfferPortalService.getOffer';
import decideOffer from '@salesforce/apex/TM_OfferPortalService.decideOffer';

export default class TmOfferReview extends LightningElement {
    @api recordId;

    offer = null;
    isLoading = true;
    hasError = false;

    @track isDeciding = false;
    @track decideError = null;
    @track confirmDecline = false;
    @track isDecided = false;

    get navItemsJson() {
        return JSON.stringify([
            { label: 'Home',           href: '/',                current: false },
            { label: 'Open Roles',     href: '/jobs',            current: false },
            { label: 'My Applications',href: '/my-applications', current: true  }
        ]);
    }

    @wire(getOffer, { offerId: '$recordId' })
    wiredOffer({ data, error }) {
        this.isLoading = false;
        if (data) {
            this.offer = data;
            this.hasError = false;
            this.isDecided = ['Accepted', 'Declined'].includes(data.status);
        } else if (error) {
            console.error('tmOfferReview: getOffer error', error);
            this.hasError = true;
        }
    }

    get canDecide() {
        return this.offer && !this.isLoading;
    }

    handleAccept() {
        this._decide('Accept');
    }

    handleDeclinePrompt() {
        this.confirmDecline = true;
    }

    cancelDecline() {
        this.confirmDecline = false;
    }

    handleDeclineConfirm() {
        this.confirmDecline = false;
        this._decide('Decline');
    }

    async _decide(decision) {
        this.isDeciding = true;
        this.decideError = null;
        try {
            const updated = await decideOffer({ offerId: this.recordId, decision });
            this.offer = updated;
            this.isDecided = true;
        } catch (err) {
            this.decideError = err?.body?.message || 'An error occurred. Please try again.';
        } finally {
            this.isDeciding = false;
        }
    }
}
