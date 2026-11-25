<?php

namespace App\Support;

use App\Enums\UserStatus;
use App\Models\User;

class Realtime
{
    public static function citySlug(?string $city): ?string
    {
        $normalized = User::normalizeCityName($city);
        if ($normalized === null) {
            return null;
        }

        return str_replace(' ', '-', $normalized);
    }

    /**
     * IDs de profissionais ativos que atendem a cidade.
     *
     * @return list<int>
     */
    public static function professionalIdsServingCity(?string $city): array
    {
        if (User::normalizeCityName($city) === null) {
            return [];
        }

        return User::query()
            ->select(['id', 'city', 'type', 'status'])
            ->where('type', 'professional')
            ->where('status', UserStatus::Ativo)
            ->with(['addresses:id,user_id,city', 'professionalProfile:id,user_id,region'])
            ->get()
            ->filter(fn (User $user) => $user->servesCity($city))
            ->map(fn (User $user) => (int) $user->id)
            ->values()
            ->all();
    }
}
