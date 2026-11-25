<?php

use App\Models\User;
use App\Support\Realtime;
use Illuminate\Support\Facades\Broadcast;

Broadcast::channel('user.{id}', function (User $user, int|string $id): bool {
    return (int) $user->id === (int) $id;
});

Broadcast::channel('city.{slug}', function (User $user, string $slug): bool {
    if (! $user->isProfessional() || ! $user->isActive()) {
        return false;
    }

    foreach ($user->servingCities() as $city) {
        if (Realtime::citySlug($city) === $slug) {
            return true;
        }
    }

    return false;
});
