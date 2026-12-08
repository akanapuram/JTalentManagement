import { LightningElement, api, track } from 'lwc';

const LEADERS = [
    {
        id: 'ceo',
        role: 'Chief Executive Officer',
        shortRole: 'CEO',
        name: 'Elena Vargas',
        initials: 'EV',
        accent: 'ceo',
        summary: 'Leads Government of the Future’s federal mission and operating agenda.',
        background:
            'Elena has served as CEO of Government of the Future for six years, after senior roles at OMB and a Cabinet-level digital services office. ' +
            'She sets agency strategy across shared services, workforce modernization, and cross-department delivery partnerships. ' +
            'She holds an MPA from Georgetown and chairs an interagency council on the future of federal work.'
    },
    {
        id: 'cfo',
        role: 'Chief Financial Officer',
        shortRole: 'CFO',
        name: 'Marcus Chen',
        initials: 'MC',
        accent: 'cfo',
        summary: 'Oversees federal appropriations, working capital funds, and fiscal controls.',
        background:
            'Marcus manages budgeting, acquisition finance, and performance reporting for Government of the Future’s federal services portfolio. ' +
            'He previously led financial management for a large shared-services bureau and helped stand up multi-year IT working capital models. ' +
            'He is a CPA and regularly briefs Appropriation and oversight staff on stewardship of taxpayer resources.'
    },
    {
        id: 'cto',
        role: 'Chief Technology Officer',
        shortRole: 'CTO',
        name: 'Priya Nair',
        initials: 'PN',
        accent: 'cto',
        summary: 'Delivers secure, accessible platforms for federal agencies and the public.',
        background:
            'Priya leads engineering, cybersecurity, and platform reliability for Government of the Future’s federal technology services. ' +
            'She previously built citizen-facing and internal systems for large federal programs and champions Zero Trust, FedRAMP-ready delivery, and Section 508 accessibility. ' +
            'She holds an M.S. in Computer Science and mentors technologists entering federal service.'
    }
];

export default class TmRecruitmentHome extends LightningElement {
    @api jobsPath = 'job-board';
    @api companyName = 'Government of the Future';

    @track flippedIds = [];

    get jobsHref() {
        return `${this._communityBase()}/${(this.jobsPath || 'job-board').replace(/^\//, '')}`;
    }

    get leaders() {
        const flipped = new Set(this.flippedIds);
        return LEADERS.map((leader) => {
            const isFlipped = flipped.has(leader.id);
            return {
                ...leader,
                cardClass: `tm-rh__card tm-rh__card--${leader.accent}${isFlipped ? ' tm-rh__card--flipped' : ''}`,
                faceClass: `tm-rh__face tm-rh__face--${leader.accent}`,
                ariaPressed: isFlipped ? 'true' : 'false',
                hint: isFlipped ? 'Click to flip back' : 'Click to read background'
            };
        });
    }

    handleFlip(event) {
        const id = event.currentTarget.dataset.id;
        if (!id) {
            return;
        }
        if (this.flippedIds.includes(id)) {
            this.flippedIds = this.flippedIds.filter((x) => x !== id);
        } else {
            this.flippedIds = [...this.flippedIds, id];
        }
    }

    handleKeydown(event) {
        if (event.key === 'Enter' || event.key === ' ') {
            event.preventDefault();
            this.handleFlip(event);
        }
    }

    _communityBase() {
        try {
            const path = window.location.pathname || '';
            const idx = path.indexOf('/s/');
            if (idx >= 0) {
                return path.substring(0, idx + 2);
            }
        } catch (e) {
            // ignore
        }
        return '/recruitmentapplicant/s';
    }
}
