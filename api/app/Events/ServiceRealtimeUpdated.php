<?php

namespace App\Events;

use App\Models\ServiceRequest;
use App\Support\Realtime;
use Illuminate\Broadcasting\InteractsWithSockets;
use Illuminate\Broadcasting\PrivateChannel;
use Illuminate\Contracts\Broadcasting\ShouldBroadcastNow;
use Illuminate\Foundation\Events\Dispatchable;
use Illuminate\Queue\SerializesModels;

class ServiceRealtimeUpdated implements ShouldBroadcastNow
{
    use Dispatchable, InteractsWithSockets, SerializesModels;

    /**
     * @param  list<int|string>  $extraUserIds
     */
    public function __construct(
        public ServiceRequest $serviceRequest,
        public string $action,
        public array $extraUserIds = [],
    ) {
        // Garante entrega a todos os sockets (apps mobile não enviam socket_id).
        $this->broadcastToEveryone();
    }

    /**
     * Só quem precisa receber: cada interessado no próprio canal privado.
     *
     * - cliente dono do pedido;
     * - profissional atribuído;
     * - profissionais que enviaram proposta (ex.: perderam a disputa);
     * - enquanto o pedido está aberto, profissionais ativos que atendem a cidade.
     *
     * @return array<int, PrivateChannel>
     */
    public function broadcastOn(): array
    {
        $ids = collect([
            $this->serviceRequest->client_id,
            $this->serviceRequest->professional_id,
            ...$this->extraUserIds,
            ...$this->serviceRequest->proposals()->pluck('professional_id')->all(),
        ]);

        if ($this->serviceRequest->professional_id === null) {
            $ids = $ids->merge(
                Realtime::professionalIdsServingCity($this->serviceRequest->city)
            );
        }

        return $ids
            ->filter()
            ->map(fn ($id) => (int) $id)
            ->unique()
            ->values()
            ->map(fn (int $id) => new PrivateChannel('user.'.$id))
            ->all();
    }

    public function broadcastAs(): string
    {
        return 'service.updated';
    }

    /**
     * @return array<string, mixed>
     */
    public function broadcastWith(): array
    {
        return [
            'action' => $this->action,
            'service_request_id' => $this->serviceRequest->id,
            'status' => $this->serviceRequest->status,
            'city' => $this->serviceRequest->city,
            'client_id' => $this->serviceRequest->client_id,
            'professional_id' => $this->serviceRequest->professional_id,
        ];
    }
}
