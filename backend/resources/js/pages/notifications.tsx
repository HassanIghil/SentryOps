import { Head, router } from '@inertiajs/react';
import { AlertOctagon, BellRing, Trash2 } from 'lucide-react';
import { Button } from '@/components/ui/button';
import { Card, CardContent } from '@/components/ui/card';
import { notifications } from '@/routes';
import { cn } from '@/lib/utils';

type NotificationItem = {
    id: number;
    type: string;
    title: string;
    body: string;
    hostname: string | null;
    run_id: number | null;
    is_read: boolean;
    created_at: string | null;
};

type Props = {
    notifications: {
        data: NotificationItem[];
        current_page: number;
        last_page: number;
        total: number;
    };
    unread_count: number;
};

function relativeTime(iso: string | null): string {
    if (!iso) return '';
    const then = new Date(iso);
    const diffSeconds = Math.round((then.getTime() - Date.now()) / 1000);
    const rtf = new Intl.RelativeTimeFormat('en', { numeric: 'auto' });
    const abs = Math.abs(diffSeconds);
    if (abs < 60) return rtf.format(diffSeconds, 'second');
    if (abs < 3600) return rtf.format(Math.round(diffSeconds / 60), 'minute');
    if (abs < 86400) return rtf.format(Math.round(diffSeconds / 3600), 'hour');
    return rtf.format(Math.round(diffSeconds / 86400), 'day');
}

export default function NotificationsPage({
    notifications: page,
    unread_count,
}: Props) {
    const items = page.data ?? [];

    return (
        <>
            <Head title="Notifications" />

            <div className="flex flex-col gap-6 p-4 sm:p-6">
                <div className="flex flex-wrap items-center justify-between gap-3">
                    <div>
                        <h1 className="text-xl font-semibold tracking-tight">
                            Notifications
                            {unread_count > 0 && (
                                <span className="ml-2 inline-flex items-center rounded-full bg-red-100 px-2 py-0.5 text-xs font-medium text-red-700 dark:bg-red-900/40 dark:text-red-300">
                                    {unread_count} unread
                                </span>
                            )}
                        </h1>
                        <p className="mt-1 text-sm text-muted-foreground">
                            Alert history from failed backups and breached rules
                        </p>
                    </div>

                    {items.length > 0 && (
                        <div className="flex gap-2">
                            {unread_count > 0 && (
                                <Button
                                    variant="outline"
                                    size="sm"
                                    onClick={() =>
                                        router.post('/notifications/read-all')
                                    }
                                >
                                    <BellRing className="size-4" />
                                    Mark all read
                                </Button>
                            )}
                            <Button
                                variant="outline"
                                size="sm"
                                onClick={() =>
                                    router.post('/notifications/clear')
                                }
                            >
                                <Trash2 className="size-4" />
                                Clear all
                            </Button>
                        </div>
                    )}
                </div>

                {items.length === 0 ? (
                    <Card>
                        <CardContent className="flex flex-col items-center gap-2 py-16 text-center">
                            <BellRing className="size-10 text-muted-foreground/50" />
                            <p className="font-medium">No alerts</p>
                            <p className="text-sm text-muted-foreground">
                                All systems operational
                            </p>
                        </CardContent>
                    </Card>
                ) : (
                    <div className="flex flex-col gap-3">
                        {items.map((item) => {
                            const isFail = item.type === 'sync_fail';
                            const Icon = isFail ? AlertOctagon : BellRing;
                            return (
                                <Card
                                    key={item.id}
                                    className={cn(
                                        'overflow-hidden',
                                        !item.is_read && 'border-l-4',
                                        !item.is_read &&
                                            (isFail
                                                ? 'border-l-red-500'
                                                : 'border-l-orange-400'),
                                    )}
                                >
                                    <CardContent className="flex items-start gap-4 p-4">
                                        <div
                                            className={cn(
                                                'mt-0.5 flex size-9 shrink-0 items-center justify-center rounded-lg',
                                                isFail
                                                    ? 'bg-red-100 text-red-600 dark:bg-red-900/40 dark:text-red-400'
                                                    : 'bg-orange-100 text-orange-600 dark:bg-orange-900/40 dark:text-orange-400',
                                            )}
                                        >
                                            <Icon className="size-5" />
                                        </div>
                                        <div className="min-w-0 flex-1">
                                            <div className="flex items-center justify-between gap-2">
                                                <p className="truncate text-sm font-semibold">
                                                    {item.title}
                                                </p>
                                                <span className="shrink-0 text-xs text-muted-foreground">
                                                    {relativeTime(
                                                        item.created_at,
                                                    )}
                                                </span>
                                            </div>
                                            <p className="mt-1 text-sm text-muted-foreground">
                                                {item.body}
                                            </p>
                                            {item.run_id && (
                                                <p className="mt-1 text-xs text-muted-foreground/70">
                                                    Run #{item.run_id}
                                                    {item.hostname
                                                        ? ` · ${item.hostname}`
                                                        : ''}
                                                </p>
                                            )}
                                        </div>
                                    </CardContent>
                                </Card>
                            );
                        })}
                    </div>
                )}
            </div>
        </>
    );
}

NotificationsPage.layout = {
    breadcrumbs: [
        {
            title: 'Notifications',
            href: notifications(),
        },
    ],
};
