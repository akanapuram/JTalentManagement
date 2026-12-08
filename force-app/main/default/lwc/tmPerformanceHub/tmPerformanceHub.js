import { LightningElement, wire, track } from 'lwc';
import getMyPerformanceReviews from '@salesforce/apex/TM_EmployeeHubService.getMyPerformanceReviews';
import updateEmployeeComments from '@salesforce/apex/TM_EmployeeHubService.updateEmployeeComments';

export default class TmPerformanceHub extends LightningElement {
    @track _reviews = [];
    isLoading = true;
    hasError = false;

    // Map reviewId -> { employeeComments, isSaving, savedMsg }
    @track _reviewState = {};

    get navItemsJson() {
        return JSON.stringify([
            { label: 'Home',       href: '/home',        current: false },
            { label: 'Employment', href: '/employment',  current: false },
            { label: 'Benefits',   href: '/benefits',    current: false },
            { label: 'Performance',href: '/performance', current: true  },
            { label: 'Profile',    href: '/profile',     current: false }
        ]);
    }

    @wire(getMyPerformanceReviews)
    wiredReviews({ data, error }) {
        this.isLoading = false;
        if (data) {
            this._reviews = data;
            const state = {};
            data.forEach(r => {
                state[r.id] = {
                    employeeComments: r.employeeComments || '',
                    isSaving: false,
                    savedMsg: null
                };
            });
            this._reviewState = state;
        } else if (error) {
            console.error('tmPerformanceHub: error', error);
            this.hasError = true;
        }
    }

    get reviews() {
        return this._reviews.map(r => ({
            ...r,
            employeeComments: this._reviewState[r.id]?.employeeComments ?? (r.employeeComments || ''),
            isSaving:         this._reviewState[r.id]?.isSaving ?? false,
            savedMsg:         this._reviewState[r.id]?.savedMsg ?? null
        }));
    }

    get hasReviews() { return !this.isLoading && !this.hasError && this._reviews.length > 0; }
    get showEmpty()  { return !this.isLoading && !this.hasError && this._reviews.length === 0; }

    handleCommentInput(event) {
        const reviewId = event.target.dataset.reviewId;
        if (this._reviewState[reviewId] !== undefined) {
            this._reviewState = {
                ...this._reviewState,
                [reviewId]: { ...this._reviewState[reviewId], employeeComments: event.target.value, savedMsg: null }
            };
        }
    }

    async handleCommentSave(event) {
        event.preventDefault();
        const reviewId = event.currentTarget.dataset.reviewId;
        const state    = this._reviewState[reviewId];
        if (!state) return;

        this._reviewState = {
            ...this._reviewState,
            [reviewId]: { ...state, isSaving: true, savedMsg: null }
        };

        try {
            await updateEmployeeComments({ reviewId, comments: state.employeeComments });
            this._reviewState = {
                ...this._reviewState,
                [reviewId]: { ...this._reviewState[reviewId], isSaving: false, savedMsg: 'Saved!' }
            };
        } catch (err) {
            console.error('tmPerformanceHub: updateEmployeeComments error', err);
            this._reviewState = {
                ...this._reviewState,
                [reviewId]: { ...this._reviewState[reviewId], isSaving: false, savedMsg: 'Save failed. Try again.' }
            };
        }
    }
}
